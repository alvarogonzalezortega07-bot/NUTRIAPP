package es.nutriapp.nutriapp

import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Actualización automática NATIVA de NUTRIAPP (no depende de que la parte
 * Flutter esté abierta):
 *  1. Consulta version.json del repositorio público de actualizaciones.
 *  2. Si hay una compilación mayor que la instalada, descarga la APK
 *     (reanudable) y verifica tamaño y huella SHA-256.
 *  3. La instala con PackageInstaller y USER_ACTION_NOT_REQUIRED: con la app
 *     cerrada o en segundo plano, en el acto; con la app abierta, al salir
 *     de ella (para no cerrarla mientras se usa).
 * Se ejecuta al abrir/volver a la app y cada 30 min en segundo plano
 * (JobScheduler, también tras reiniciar el móvil). Android verifica la firma
 * antes de reemplazar la app y conserva todos sus datos.
 */
object Actualizador {
    const val URL_MANIFIESTO =
        "https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/latest/download/version.json"

    /** URL del manifiesto: la oficial, salvo en la compilación de pruebas E2E. */
    fun urlManifiesto(c: Context): String = try {
        c.packageManager.getApplicationInfo(c.packageName, android.content.pm.PackageManager.GET_META_DATA)
            .metaData?.getString("nutriapp.actualizaciones")?.takeIf { it.isNotBlank() } ?: URL_MANIFIESTO
    } catch (e: Exception) {
        URL_MANIFIESTO
    }

    /** Solo https; http únicamente hacia el propio dispositivo (pruebas E2E). */
    private fun urlPermitida(u: String) =
        u.startsWith("https://") || u.startsWith("http://127.0.0.1:") || u.startsWith("http://localhost:") ||
            u.startsWith("http://10.0.2.2:")
    private const val ID_PERIODICO = 7101
    private const val ID_INMEDIATO = 7102
    private const val PREFS = "actualizador"

    @Volatile
    var enPrimerPlano = false

    /** APK verificada que espera a que el usuario salga de la app. */
    @Volatile
    var pendiente: File? = null

    private val enCurso = AtomicBoolean(false)

    // ---------------- Programación ----------------

    fun programar(c: Context) {
        val js = c.getSystemService(JobScheduler::class.java) ?: return
        val comp = ComponentName(c, TrabajoActualizacion::class.java)
        if (js.getPendingJob(ID_PERIODICO) == null) {
            js.schedule(
                JobInfo.Builder(ID_PERIODICO, comp)
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPeriodic(30 * 60 * 1000L)
                    .setPersisted(true)
                    .build()
            )
        }
    }

    /** Comprobación inmediata en segundo plano (hilo propio). */
    fun comprobarYa(c: Context) {
        val app = c.applicationContext
        Thread { ejecutar(app) }.start()
    }

    /** Programa una comprobación en cuanto haya red (p. ej. tras reiniciar). */
    fun comprobarConRed(c: Context, esperaMs: Long = 0) {
        val js = c.getSystemService(JobScheduler::class.java) ?: return
        val b = JobInfo.Builder(ID_INMEDIATO, ComponentName(c, TrabajoActualizacion::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
        if (esperaMs > 0) b.setMinimumLatency(esperaMs)
        js.schedule(b.build())
    }

    /**
     * Android pidió confirmación con la app en segundo plano. Suele deberse
     * a su límite de una actualización silenciosa cada ~30 s por app: se
     * reintenta sola al minuto. Solo si se repite varias veces se deja la
     * confirmación para cuando el usuario abra la app.
     */
    fun confirmacionEnSegundoPlano(c: Context): Boolean {
        val p = prefs(c)
        val n = p.getInt("pendientes_seguidos", 0) + 1
        p.edit().putInt("pendientes_seguidos", n).apply()
        if (n <= 3) {
            comprobarConRed(c, 60_000L)
            return true
        }
        return false
    }

    fun instalacionCompletada(c: Context) {
        prefs(c).edit().putInt("pendientes_seguidos", 0).apply()
        necesitaConfirmar(c, false)
    }

    // ---------------- Trabajo principal ----------------

    /**
     * Desde un trabajo de JobScheduler: si ya hay una descarga en marcha
     * (iniciada con la app abierta), el trabajo espera a que termine. Así
     * Android no congela el proceso al salir de la app a media descarga.
     */
    fun ejecutarOEsperar(c: Context) {
        if (enCurso.get()) {
            while (enCurso.get()) Thread.sleep(1000)
            return
        }
        ejecutar(c)
    }

    fun ejecutar(c: Context) {
        if (!enCurso.compareAndSet(false, true)) return
        try {
            val m = leerManifiesto(urlManifiesto(c)) ?: run {
                estado(c, "No se pudo consultar la última versión (sin conexión)")
                return
            }
            val instalada = buildInstalado(c)
            prefs(c).edit()
                .putLong("ultima_comprobacion", System.currentTimeMillis())
                .putInt("ultima_publicada", m.build)
                .apply()
            if (m.build <= instalada) {
                limpiar(c, null)
                pendiente = null
                estado(c, "Al día: v$instalada instalada, v${m.build} publicada")
                return
            }
            val apk = descargar(c, m)
            if (!c.packageManager.canRequestPackageInstalls()) {
                estado(c, "v${m.build} descargada; falta el permiso «Instalar apps desconocidas» para NUTRIAPP")
                pedirPermisoUnaVez(c, m.build)
                return
            }
            if (enPrimerPlano && prefs(c).getBoolean("necesita_confirmar", false)) {
                // Android ya pidió confirmar una vez: se lanza con la app
                // delante para que su ventana aparezca y baste un toque.
                instalar(c, apk, m.build)
            } else if (enPrimerPlano) {
                pendiente = apk
                estado(c, "v${m.build} lista: se instala al salir de la app")
            } else {
                instalar(c, apk, m.build)
            }
        } catch (e: Exception) {
            estado(c, "Error: ${e.javaClass.simpleName} ${e.message ?: ""}")
        } finally {
            enCurso.set(false)
        }
    }

    /** Al salir de la app: instala la versión que estaba esperando. */
    fun alSalir(c: Context) {
        val apk = pendiente ?: run {
            // Se sale con la descarga aún en curso: un trabajo del sistema la
            // mantiene viva y la instala al terminar.
            if (enCurso.get()) comprobarConRed(c.applicationContext)
            return
        }
        pendiente = null
        val app = c.applicationContext
        Thread {
            try {
                instalar(app, apk, buildDeArchivo(apk))
            } catch (e: Exception) {
                estado(app, "Error al instalar: ${e.message}")
            }
        }.start()
    }

    // ---------------- Detalles ----------------

    private class Manifiesto(val build: Int, val apk: String, val tamano: Long, val sha256: String)

    private fun leerManifiesto(url: String): Manifiesto? = try {
        val con = abrir(url)
        try {
            if (con.responseCode != 200) null else {
                val j = JSONObject(con.inputStream.bufferedReader().readText())
                val apk = j.getString("apk")
                val sha = j.getString("sha256").lowercase(Locale.ROOT)
                if (!urlPermitida(apk) || !Regex("^[0-9a-f]{64}$").matches(sha)) null
                else Manifiesto(j.getInt("build"), apk, j.getLong("tamano"), sha)
            }
        } finally {
            con.disconnect()
        }
    } catch (e: Exception) {
        null
    }

    private fun abrir(url: String, desde: Long = 0): HttpURLConnection {
        val con = URL(url).openConnection() as HttpURLConnection
        con.instanceFollowRedirects = true
        con.connectTimeout = 20000
        con.readTimeout = 60000
        con.setRequestProperty("User-Agent", "NUTRIAPP")
        con.setRequestProperty("Cache-Control", "no-cache")
        if (desde > 0) con.setRequestProperty("Range", "bytes=$desde-")
        return con
    }

    fun buildInstalado(c: Context): Int =
        c.packageManager.getPackageInfo(c.packageName, 0).longVersionCode.toInt()

    private fun carpeta(c: Context) = File(c.filesDir, "actualizacion").apply { mkdirs() }

    private fun buildDeArchivo(f: File): Int =
        Regex("nutriapp-(\\d+)\\.apk").find(f.name)?.groupValues?.get(1)?.toInt() ?: 0

    private fun limpiar(c: Context, conservar: File?) {
        carpeta(c).listFiles()?.forEach { if (it != conservar) it.delete() }
    }

    private fun descargar(c: Context, m: Manifiesto): File {
        val destino = File(carpeta(c), "nutriapp-${m.build}.apk")
        val marca = File(carpeta(c), "nutriapp-${m.build}.ok")
        if (destino.exists() && marca.exists() && destino.length() == m.tamano) return destino
        limpiar(c, destino)
        if (destino.length() > m.tamano) destino.delete()
        estado(c, "Descargando v${m.build}…")
        var desde = destino.length()
        val con = abrir(m.apk, desde)
        try {
            val codigo = con.responseCode
            val anadir = codigo == 206 && desde > 0
            if (codigo != 200 && codigo != 206) throw IllegalStateException("HTTP $codigo")
            if (!anadir) desde = 0
            FileOutputStream(destino, anadir).use { salida ->
                con.inputStream.use { it.copyTo(salida, 256 * 1024) }
            }
        } finally {
            con.disconnect()
        }
        if (destino.length() != m.tamano) {
            throw IllegalStateException("descarga incompleta (${destino.length()}/${m.tamano}); se reanudará")
        }
        val md = MessageDigest.getInstance("SHA-256")
        destino.inputStream().use { e ->
            val buf = ByteArray(1 shl 20)
            while (true) {
                val n = e.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        val hex = md.digest().joinToString("") { "%02x".format(it) }
        if (hex != m.sha256) {
            destino.delete()
            throw IllegalStateException("huella SHA-256 distinta: descarga descartada")
        }
        marca.writeText(hex)
        return destino
    }

    fun permisoConcedido(c: Context) = c.packageManager.canRequestPackageInstalls()

    /** Abre la pantalla de Android para conceder el permiso. */
    fun abrirAjustePermiso(c: Context) {
        try {
            c.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${c.packageName}"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (e: Exception) {
        }
    }

    /**
     * Primer arranque: sin este permiso Android no deja instalar ninguna
     * actualización, así que se pide una vez (pantalla de Android, no aviso
     * de la app). Si se rechaza, se vuelve a ofrecer como mucho una vez al día.
     */
    fun pedirPermisoAlArrancar(c: Context) {
        if (permisoConcedido(c)) return
        val p = prefs(c)
        val ahora = System.currentTimeMillis()
        if (ahora - p.getLong("permiso_pedido_en", 0) < 24 * 3600 * 1000L) return
        p.edit().putLong("permiso_pedido_en", ahora).apply()
        abrirAjustePermiso(c)
    }

    private fun pedirPermisoUnaVez(c: Context, build: Int) {
        // La pantalla es de Android (no un aviso de la app) y solo se abre con
        // la app delante, una vez por versión: sin ese permiso Android no
        // deja que ninguna app instale nada.
        if (!enPrimerPlano || prefs(c).getInt("permiso_pedido", 0) == build) return
        prefs(c).edit().putInt("permiso_pedido", build).apply()
        try {
            c.startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:${c.packageName}"))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
        } catch (e: Exception) {
        }
    }

    fun instalar(c: Context, archivo: File, build: Int) {
        if (!archivo.exists()) return
        val pi = c.packageManager.packageInstaller
        // Cancela sesiones propias que hubieran quedado a medias.
        pi.mySessions.forEach { s ->
            try {
                pi.abandonSession(s.sessionId)
            } catch (e: Exception) {
            }
        }
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(c.packageName)
        params.setSize(archivo.length())
        params.setInstallReason(android.content.pm.PackageManager.INSTALL_REASON_USER)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        if (Build.VERSION.SDK_INT >= 34) {
            params.setPackageSource(PackageInstaller.PACKAGE_SOURCE_OTHER)
        }
        val id = pi.createSession(params)
        pi.openSession(id).use { sesion ->
            archivo.inputStream().use { entrada ->
                sesion.openWrite("nutriapp.apk", 0, archivo.length()).use { salida ->
                    entrada.copyTo(salida, 256 * 1024)
                    sesion.fsync(salida)
                }
            }
            val intent = Intent(c, ReceptorInstalacion::class.java)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
            val p = PendingIntent.getBroadcast(c, id, intent, flags)
            estado(c, "Instalando v$build…")
            sesion.commit(p.intentSender)
        }
    }

    // ---------------- Estado (diagnóstico de Ajustes) ----------------

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun necesitaConfirmar(c: Context, si: Boolean) {
        prefs(c).edit().putBoolean("necesita_confirmar", si).apply()
    }

    fun estado(c: Context, texto: String) {
        val hora = SimpleDateFormat("dd/MM HH:mm", Locale.getDefault()).format(Date())
        prefs(c).edit().putString("estado", "$hora · $texto").apply()
        // SEG-20: sin trazas en release (el estado queda en Ajustes).
        if ((c.applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
            android.util.Log.i("NUTRIAPP-ACT", texto)
        }
    }

    fun diagnostico(c: Context): String {
        val p = prefs(c)
        val inst = try {
            c.packageManager.getInstallSourceInfo(c.packageName).installingPackageName
        } catch (e: Exception) {
            null
        }
        val ultima = p.getLong("ultima_comprobacion", 0)
        val hora = if (ultima == 0L) "nunca" else
            SimpleDateFormat("dd/MM HH:mm", Locale.getDefault()).format(Date(ultima))
        return listOf(
            "Instalada: v${buildInstalado(c)} · publicada: v${p.getInt("ultima_publicada", 0)} (comprobado: $hora)",
            "Permiso «Instalar apps desconocidas»: ${if (c.packageManager.canRequestPackageInstalls()) "sí" else "NO"}",
            "Batería sin restricciones: ${if (Sistema.bateriaLibre(c)) "sí" else "NO"} · fabricante: ${android.os.Build.MANUFACTURER}",
            "Instalada por: ${inst ?: "desconocido"}",
            "Último intento: ${p.getString("estado", "—")}",
        ).joinToString("\n")
    }
}

/** Trabajo periódico en segundo plano (JobScheduler). */
class TrabajoActualizacion : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Thread {
            Actualizador.ejecutarOEsperar(applicationContext)
            jobFinished(params, false)
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean = true
}

/** Tras reiniciar el móvil o tras actualizarse: reprograma la comprobación. */
class ReceptorArranque : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // SEG-18: solo BOOT_COMPLETED / MY_PACKAGE_REPLACED del sistema.
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        Actualizador.programar(context)
        DescargaModelo.reanudar(context)
        if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            Actualizador.instalacionCompletada(context)
            Actualizador.estado(context, "Actualización instalada: v${Actualizador.buildInstalado(context)}")
        } else {
            Actualizador.comprobarConRed(context)
        }
    }
}

/** Resultado de cada instalación. */
class ReceptorInstalacion : BroadcastReceiver() {
    companion object {
        @Volatile
        var confirmacionPendiente: Intent? = null
    }

    override fun onReceive(context: Context, intent: Intent) {
        // SEG-18: receptor no exportado; se exige el extra de estado del
        // instalador y ninguna acción ajena.
        if (intent.action != null || !intent.hasExtra(PackageInstaller.EXTRA_STATUS)) return
        val estado = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val mensaje = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
        when (estado) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirmar: Intent? = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_INTENT)
                }
                if (!Actualizador.enPrimerPlano && Actualizador.confirmacionEnSegundoPlano(context)) {
                    Actualizador.estado(context, "Android pidió esperar: se reintenta solo en 1 min")
                    return
                }
                Actualizador.estado(context, "Android pide confirmar la actualización (solo la primera vez)")
                Actualizador.necesitaConfirmar(context, true)
                if (confirmar != null) {
                    confirmar.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    if (Actualizador.enPrimerPlano) {
                        try {
                            context.startActivity(confirmar)
                            return
                        } catch (e: Exception) {
                        }
                    }
                    // Se mostrará en cuanto se abra la app (MainActivity.onResume).
                    confirmacionPendiente = confirmar
                }
            }
            PackageInstaller.STATUS_SUCCESS -> {
                Actualizador.instalacionCompletada(context)
                Actualizador.estado(context, "Actualización instalada")
            }
            else -> Actualizador.estado(context, "Instalación fallida ($estado): $mensaje")
        }
    }
}
