package es.nutriapp.nutriapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.StatFs
import android.util.Log
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean

private const val TAG_DESCARGA_MODELO = "GemmaDownload"

/**
 * Descarga del modelo Gemma (3,7 GB) hecha por la propia app en un servicio
 * en primer plano de Android: continúa con la pantalla apagada, con la app
 * en segundo plano o tras cerrarla, por Wi-Fi o datos móviles, sin depender
 * del gestor de descargas del sistema (que en algunos móviles —p. ej.
 * HyperOS— deja en espera las descargas grandes por datos móviles).
 *
 * - Reanuda donde se quedó (cabecera Range, redirecciones manuales).
 * - Reintenta sola con espera creciente si se corta la red.
 * - Verifica la huella SHA-256 publicada y deja la marca «.ok» que la parte
 *   Flutter comprueba (mismo formato que DescargaVerificada).
 * - Si Android no permite iniciar el servicio (segundo plano), sigue con un
 *   trabajo programado de JobScheduler.
 */
object DescargaModelo {
    // SEG-20: trazas solo en compilaciones depurables.
    internal fun esDebug(ctx: Context): Boolean =
        (ctx.applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0

    private const val PREFS = "descarga_modelo"
    private const val ID_TRABAJO = 7202
    private const val CLAVE_SOLICITADA = "solicitada_por_usuario"
    private const val CLAVE_FALLO_FINAL = "fallo_final"
    private const val CLAVE_FALLOS_SHA = "fallos_sha"
    private const val CLAVE_PAUSADA = "pausada"
    private const val MAX_REINTENTOS_RED = 8
    const val CANAL = "descarga_ia"
    const val ID_NOTIF = 7203

    private val enCurso = AtomicBoolean(false)

    @Volatile
    var bytes: Long = 0

    @Volatile
    var verificando = false

    @Volatile
    var cancelar = false

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    class Spec(val url: String, val destino: File, val tamano: Long, val sha: String) {
        val parte get() = File(destino.path + ".parte")
        val marca get() = File(destino.path + ".ok")
    }

    private fun spec(c: Context): Spec? {
        val p = prefs(c)
        // Conservamos la ruta heredada para verificar o recuperar el modelo.
        val destino = p.getString("destino", null)
            ?: p.getString("nombre", null)?.let { File(File(c.filesDir, "modelos"), it).path }
            ?: return null
        return Spec(
            p.getString("url", null) ?: return null,
            File(destino),
            p.getLong("tamano", 0),
            p.getString("sha", null) ?: return null,
        )
    }

    fun listoAhora(c: Context) = spec(c)?.let { listo(it) } ?: false
    fun ocupado() = enCurso.get()
    fun solicitada(c: Context) = prefs(c).getBoolean(CLAVE_SOLICITADA, false)
    fun pausada(c: Context) = prefs(c).getBoolean(CLAVE_PAUSADA, false)

    /**
     * Comprobación barata (tamaño + SHA de la marca). Nunca re-hashea: [listo]
     * se llama desde el hilo principal. Si el mtime cambió, Dart re-verifica
     * en un aislado y [ejecutar] re-hashea en el hilo de fondo.
     */
    fun listo(s: Spec): Boolean {
        if (!s.destino.exists() || s.destino.length() != s.tamano) return false
        val marca = MarcaModelo.leer(s.marca) ?: return false
        if (!marca.sha256.equals(s.sha, ignoreCase = true)) return false
        if (marca.tamano != null && marca.tamano != s.tamano) return false
        // IA-07: legado o mtime distinto no es «listo» sin re-hash en fondo.
        if (marca.mtimeMs == null || marca.mtimeMs != s.destino.lastModified()) return false
        return true
    }

    /** Re-hashea el archivo ya presente si tamaño/mtime no coinciden con la marca. */
    private fun revalidarSiHaceFalta(s: Spec): Boolean {
        if (!s.destino.exists() || s.destino.length() != s.tamano) return false
        val marca = MarcaModelo.leer(s.marca)
        if (marca != null && marca.coincideSinRehash(s.sha, s.tamano, s.destino.lastModified())) {
            return true
        }
        if (marca != null && !marca.sha256.equals(s.sha, ignoreCase = true) &&
            !marca.requiereRehash(s.tamano, s.destino.lastModified())
        ) {
            return false
        }
        verificando = true
        return try {
            val hex = huella(s.destino)
            if (hex != s.sha) {
                s.marca.delete()
                false
            } else {
                MarcaModelo.escribir(s.marca, s.sha, s.tamano, s.destino.lastModified())
                true
            }
        } finally {
            verificando = false
        }
    }

    /**
     * Guarda qué descargar y la inicia (idempotente).
     *
     * IA-01: iniciar el MISMO modelo no limpia la pausa del usuario: pausar
     * y reiniciar la app no reanuda la descarga (tampoco con datos móviles).
     * Solo [reanudarUsuario] levanta la pausa; un modelo distinto sí la
     * reinicia porque es una descarga nueva pedida explícitamente.
     */
    fun iniciar(c: Context, url: String, destino: String, tamano: Long, sha: String) {
        val p = prefs(c)
        val mismoModelo = p.getString("url", null) == url &&
            p.getString("destino", null) == destino &&
            p.getLong("tamano", 0) == tamano &&
            p.getString("sha", null) == sha
        val editor = p.edit().putString("url", url).putString("destino", destino)
            .putLong("tamano", tamano).putString("sha", sha)
            .putBoolean(CLAVE_SOLICITADA, true).putBoolean(CLAVE_FALLO_FINAL, false)
        if (mismoModelo && p.getBoolean(CLAVE_PAUSADA, false)) {
            editor.putBoolean(CLAVE_PAUSADA, true)
                .putString("error", "Descarga en pausa")
                .putString("codigo", "pausada")
        } else {
            editor.putBoolean(CLAVE_PAUSADA, false)
                .putInt(CLAVE_FALLOS_SHA, 0).remove("error").remove("codigo")
        }
        editor.apply()
        limpiarDescargaAntigua(c)
        asegurar(c)
    }

    /** Tras reiniciar o actualizar, continúa una descarga ya iniciada. */
    fun reanudar(c: Context) {
        val s = spec(c) ?: return
        val p = prefs(c)
        p.edit().putInt("comprobaciones", p.getInt("comprobaciones", 0) + 1).apply()
        if (!p.getBoolean(CLAVE_SOLICITADA, false) || p.getBoolean(CLAVE_PAUSADA, false)) {
            informe(c)
            return
        }
        if (listo(s)) completar(c) else asegurar(c)
        informe(c)
    }

    /** Pausa sin borrar el archivo parcial. */
    fun pausar(c: Context) {
        cancelar = true
        prefs(c).edit().putBoolean(CLAVE_PAUSADA, true).putString("error", "Descarga en pausa")
            .putString("codigo", "pausada").apply()
        informe(c)
    }

    fun reanudarUsuario(c: Context) {
        prefs(c).edit().putBoolean(CLAVE_PAUSADA, false).putBoolean(CLAVE_SOLICITADA, true)
            .putBoolean(CLAVE_FALLO_FINAL, false).remove("error").remove("codigo").apply()
        cancelar = false
        asegurar(c)
        informe(c)
    }

    fun asegurar(c: Context) {
        val s = spec(c) ?: return
        val p = prefs(c)
        if (!p.getBoolean(CLAVE_SOLICITADA, false) || p.getBoolean(CLAVE_FALLO_FINAL, false)) return
        if (p.getBoolean(CLAVE_PAUSADA, false)) return
        if (listo(s) || enCurso.get()) return
        try {
            if (esDebug(c)) Log.i(TAG_DESCARGA_MODELO, "solicitud aceptada; iniciando servicio")
            val i = Intent(c, ServicioDescargaModelo::class.java)
            if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
        } catch (e: Exception) {
            // Android no deja iniciar servicios en segundo plano: trabajo programado.
            if (esDebug(c)) Log.e(TAG_DESCARGA_MODELO, "no se pudo iniciar el servicio; se programa reintento", e)
            programarTrabajo(c)
        }
    }

    fun programarTrabajo(c: Context) {
        val p = prefs(c)
        if (!p.getBoolean(CLAVE_SOLICITADA, false) || p.getBoolean(CLAVE_FALLO_FINAL, false)) return
        if (p.getBoolean(CLAVE_PAUSADA, false)) return
        val js = c.getSystemService(JobScheduler::class.java) ?: return
        js.schedule(
            JobInfo.Builder(ID_TRABAJO, ComponentName(c, TrabajoDescargaModelo::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPersisted(true)
                .build()
        )
    }

    /** Versiones anteriores usaban el gestor de descargas (Android/data). */
    private fun limpiarDescargaAntigua(c: Context) {
        try {
            val id = prefs(c).getLong("id", -1)
            if (id >= 0) c.getSystemService(android.app.DownloadManager::class.java).remove(id)
            prefs(c).edit().remove("id").apply()
            c.getExternalFilesDir(null)?.let { File(it, "modelos").deleteRecursively() }
        } catch (e: Exception) {
        }
    }

    fun estado(c: Context): Map<String, Any?> {
        val s = spec(c) ?: return mapOf("listo" to false, "bytes" to 0L)
        val p = prefs(c)
        if (listo(s)) {
            if (p.getBoolean(CLAVE_SOLICITADA, false)) completar(c)
            return mapOf("listo" to true, "bytes" to s.tamano, "ruta" to s.destino.path)
        }
        // IA-04: estado() es puro: sondear no arranca la descarga.
        val hechos = if (enCurso.get() && bytes > 0) bytes else (if (s.parte.exists()) s.parte.length() else 0L)
        // IA-48: velocidad persistida (ETA tras reiniciar) y red móvil.
        val velocidad = p.getLong("velocidad_bps", 0L)
        val restanteSeg = if (velocidad > 0 && s.tamano > hechos) (s.tamano - hechos) / velocidad else -1L
        val cm = c.getSystemService(android.net.ConnectivityManager::class.java)
        val caps = try { cm?.getNetworkCapabilities(cm.activeNetwork) } catch (_: Exception) { null }
        val movil = caps?.hasTransport(android.net.NetworkCapabilities.TRANSPORT_CELLULAR) == true &&
            caps.hasTransport(android.net.NetworkCapabilities.TRANSPORT_WIFI) != true
        return mapOf(
            "listo" to false,
            "bytes" to hechos,
            "tamano" to s.tamano,
            "verificando" to verificando,
            "solicitada" to p.getBoolean(CLAVE_SOLICITADA, false),
            "pausada" to p.getBoolean(CLAVE_PAUSADA, false),
            "falloFinal" to p.getBoolean(CLAVE_FALLO_FINAL, false),
            "terminal" to (!p.getBoolean(CLAVE_SOLICITADA, false) || p.getBoolean(CLAVE_FALLO_FINAL, false)),
            "ocupado" to enCurso.get(),
            "error" to p.getString("error", null),
            "codigo" to p.getString("codigo", null),
            "velocidadBps" to velocidad,
            "restanteSeg" to restanteSeg,
            "datosMoviles" to movil,
        )
    }

    private fun error(c: Context, t: String?, codigo: String? = null) {
        val e = prefs(c).edit().putString("error", t).putString("codigo", if (t == null) null else codigo)
        if (t == null) e.putBoolean(CLAVE_FALLO_FINAL, false)
        e.apply()
        informe(c)
    }

    private fun completar(c: Context) {
        prefs(c).edit().putBoolean(CLAVE_SOLICITADA, false).putBoolean(CLAVE_FALLO_FINAL, false)
            .remove("error").remove("codigo").apply()
        c.getSystemService(JobScheduler::class.java)?.cancel(ID_TRABAJO)
    }

    private fun falloFinal(c: Context, mensaje: String, codigo: String) {
        prefs(c).edit().putBoolean(CLAVE_SOLICITADA, false).putBoolean(CLAVE_FALLO_FINAL, true)
            .putString("error", mensaje).putString("codigo", codigo).apply()
        c.getSystemService(JobScheduler::class.java)?.cancel(ID_TRABAJO)
        informe(c)
    }

    /** Descargas iniciadas en total (para comprobar que no se repiten). */
    private fun contarDescarga(c: Context) {
        val p = prefs(c)
        p.edit().putInt("descargas", p.getInt("descargas", 0) + 1).apply()
    }

    /** Espacio libre suficiente para lo que falta más 300 MB de margen. */
    private fun hayEspacio(s: Spec): Boolean = try {
        val libre = StatFs(s.destino.parentFile!!.path).availableBytes
        val falta = (s.tamano - (if (s.parte.exists()) s.parte.length() else 0L)).coerceAtLeast(0L)
        libre >= falta + 300L * 1024 * 1024
    } catch (e: Exception) {
        true
    }

    /**
     * Estado técnico (sin datos de salud) en la carpeta propia de la app, para
     * el diagnóstico y la prueba automática: bytes, total, listo y error.
     */
    fun informe(c: Context) {
        try {
            val s = spec(c) ?: return
            val dir = c.getExternalFilesDir(null) ?: return
            val parte = if (s.parte.exists()) s.parte.length() else 0L
            File(dir, "estado_ia.txt").writeText(
                "listo=${listo(s)}\nbytes=${if (listo(s)) s.tamano else parte}\ntotal=${s.tamano}\n" +
                    "verificando=$verificando\nerror=${prefs(c).getString("error", "")}\n" +
                    "solicitada=${prefs(c).getBoolean(CLAVE_SOLICITADA, false)}\n" +
                    "pausada=${prefs(c).getBoolean(CLAVE_PAUSADA, false)}\n" +
                    "falloFinal=${prefs(c).getBoolean(CLAVE_FALLO_FINAL, false)}\n" +
                    "codigo=${prefs(c).getString("codigo", "")}\n" +
                    "descargas=${prefs(c).getInt("descargas", 0)}\n" +
                    "comprobaciones=${prefs(c).getInt("comprobaciones", 0)}\n"
            )
        } catch (e: Exception) {
        }
    }

    /**
     * Trabajo completo: descarga (reanudable) + verificación. Devuelve true
     * si el modelo queda listo. [progreso] recibe los bytes descargados.
     */
    fun ejecutar(c: Context, progreso: (Long, Long) -> Unit): Boolean {
        val s = spec(c) ?: return false
        if (!prefs(c).getBoolean(CLAVE_SOLICITADA, false)) return false
        if (prefs(c).getBoolean(CLAVE_PAUSADA, false)) return false
        if (listo(s)) {
            completar(c)
            return true
        }
        if (revalidarSiHaceFalta(s)) {
            completar(c)
            return true
        }
        if (!enCurso.compareAndSet(false, true)) return false
        cancelar = false
        val pm = c.getSystemService(PowerManager::class.java)
        val wl = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "nutriapp:modelo")
        wl.acquire(4 * 3600 * 1000L)
        try {
            s.destino.parentFile?.mkdirs()
            if (!hayEspacio(s)) {
                error(c, "Espacio insuficiente: libera espacio y la descarga continuará sola " +
                    "(Gemma necesita %.1f GB)".format(s.tamano / 1e9), "sin_espacio")
                programarTrabajo(c)
                return false
            }
            contarDescarga(c)
            bytes = if (s.parte.exists()) s.parte.length() else 0L
            var intentos = 0
            while (!cancelar) {
                try {
                    tramo(c, s, progreso)
                    break
                } catch (e: SinReanudar) {
                    // IA-10: 416 cuenta como intento, con espera y tope.
                    s.parte.delete()
                    intentos++
                    if (intentos >= MAX_REINTENTOS_RED) {
                        falloFinal(c, "El servidor no permite reanudar la descarga.", "sin_conexion")
                        return false
                    }
                    Thread.sleep(minOf(30_000L, 3_000L * intentos))
                } catch (e: Exception) {
                    intentos++
                    if (esDebug(c)) Log.w(TAG_DESCARGA_MODELO, "fallo de transporte; reintento $intentos", e)
                    error(c, "Sin conexión o corte de red: se reintenta (${e.message ?: e.javaClass.simpleName})", "sin_conexion")
                    if (intentos >= MAX_REINTENTOS_RED) {
                        error(c, "Sin conexión: la descarga se reanudará sola donde se quedó.", "sin_conexion")
                        programarTrabajo(c)
                        return false
                    }
                    Thread.sleep(minOf(30_000L, 3_000L * intentos))
                }
            }
            if (cancelar) {
                if (prefs(c).getBoolean(CLAVE_PAUSADA, false)) informe(c)
                return false
            }
            error(c, null)
            verificando = true
            val hex = huella(s.parte)
            verificando = false
            if (hex != s.sha) {
                s.parte.delete()
                val fallos = prefs(c).getInt(CLAVE_FALLOS_SHA, 0) + 1
                prefs(c).edit().putInt(CLAVE_FALLOS_SHA, fallos).apply()
                if (fallos >= 3) {
                    falloFinal(c, "El archivo no supera SHA-256 tras 3 intentos. Se puede reintentar desde Ajustes.", "verificacion")
                } else {
                    error(c, "La descarga no superó SHA-256 (intento $fallos de 3); se volverá a descargar", "verificacion")
                }
                return false
            }
            // IA-08: promoción con respaldo, sin ventana sin archivo.
            val respaldo = File(s.destino.path + ".anterior")
            if (respaldo.exists()) respaldo.delete()
            val habiaDestino = s.destino.exists()
            if (habiaDestino && !s.destino.renameTo(respaldo)) {
                throw IllegalStateException("no se pudo respaldar el modelo anterior")
            }
            if (!s.parte.renameTo(s.destino)) {
                if (habiaDestino && respaldo.exists()) respaldo.renameTo(s.destino)
                throw IllegalStateException("no se pudo mover el modelo")
            }
            if (respaldo.exists()) respaldo.delete()
            MarcaModelo.escribir(s.marca, s.sha, s.tamano, s.destino.lastModified())
            completar(c)
            informe(c)
            // Modelos anteriores (otra versión o variante): fuera.
            // IA-08: lista blanca: solo modelos .litertlm antiguos; nunca
            // metadatos (.comprobada, .fallos_e4b, .ok de otra variante).
            s.destino.parentFile?.listFiles()?.forEach {
                if (it.isFile && it.name.endsWith(".litertlm") && it.path != s.destino.path) it.delete()
            }
            return true
        } catch (e: Exception) {
            error(c, "Error: ${e.message}")
            return false
        } finally {
            verificando = false
            if (wl.isHeld) wl.release()
            enCurso.set(false)
        }
    }

    private class SinReanudar : Exception()

    private fun tramo(c: Context, s: Spec, progreso: (Long, Long) -> Unit) {
        var desde = if (s.parte.exists()) s.parte.length() else 0L
        if (desde > s.tamano) {
            s.parte.delete()
            desde = 0
        }
        if (desde == s.tamano) return
        var url = URL(s.url)
        var con: HttpURLConnection
        var saltos = 0
        while (true) {
            con = url.openConnection() as HttpURLConnection
            con.instanceFollowRedirects = false
            con.connectTimeout = 30_000
            con.readTimeout = 20_000
            con.setRequestProperty("User-Agent", "NUTRIAPP")
            if (desde > 0) con.setRequestProperty("Range", "bytes=$desde-")
            val code = con.responseCode
            if (esDebug(c)) Log.i(TAG_DESCARGA_MODELO, "respuesta HTTP=$code; offset=$desde")
            if (code in 300..399) {
                val loc = con.getHeaderField("Location") ?: throw IllegalStateException("redirección sin destino")
                con.disconnect()
                url = URL(url, loc)
                if (++saltos > 10) throw IllegalStateException("demasiadas redirecciones")
                continue
            }
            if (code == 416) {
                if (desde == s.tamano) return
                throw SinReanudar() // IA-10: contado por el llamador
            }
            if (code != 200 && code != 206) throw IllegalStateException("HTTP $code")
            if (desde > 0 && code == 200) {
                // El servidor no admite reanudar: se empieza de cero.
                s.parte.delete()
                desde = 0
            }
            // IA-09: Content-Range/Content-Length exactos del tramo.
            if (code == 206) {
                val rango = con.getHeaderField("Content-Range")?.trim()
                val esperado = "bytes $desde-${s.tamano - 1}/${s.tamano}"
                if (rango != esperado) throw IllegalStateException("Content-Range no válido")
                val len = con.contentLengthLong
                if (len >= 0 && len != s.tamano - desde) throw IllegalStateException("Content-Length no válido")
            } else {
                val len = con.contentLengthLong
                if (len >= 0 && len != s.tamano) throw IllegalStateException("Content-Length no válido")
            }
            break
        }
        try {
            FileOutputStream(s.parte, desde > 0).use { salida ->
                con.inputStream.use { entrada ->
                    val buf = ByteArray(1 shl 20)
                    var total = desde
                    val inicioTramo = System.currentTimeMillis()
                    var ultimo = 0L
                    var ultimoInforme = 0L
                    while (!cancelar) {
                        val n = entrada.read(buf)
                        if (n < 0) break
                        // IA-09: cota durante la recepción.
                        if (total + n > s.tamano) throw IllegalStateException("descarga supera el tamaño esperado")
                        salida.write(buf, 0, n)
                        total += n
                        bytes = total
                        val ahora = System.currentTimeMillis()
                        if (ahora - ultimo > 1000) {
                            ultimo = ahora
                            progreso(total, s.tamano)
                            if (ahora - ultimoInforme > 5000) {
                                ultimoInforme = ahora
                                // IA-48: velocidad para ETA tras reiniciar.
                                val transcurrido = (ahora - inicioTramo).coerceAtLeast(1L)
                                val bps = (total - desde) * 1000L / transcurrido
                                if (bps > 0) prefs(c).edit().putLong("velocidad_bps", bps).apply()
                                informe(c)
                            }
                        }
                    }
                }
            }
        } finally {
            con.disconnect()
        }
        if (!cancelar && s.parte.length() != s.tamano) throw IllegalStateException("conexión cortada")
    }

    private fun huella(f: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        f.inputStream().use { e ->
            val buf = ByteArray(4 shl 20)
            while (true) {
                val n = e.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }
}

/** Servicio en primer plano que hace la descarga (notificación discreta). */
class ServicioDescargaModelo : Service() {
    @Volatile
    private var trabajando = false

    override fun onBind(intent: Intent?): IBinder? = null

    private fun notificacion(pct: Int, verificando: Boolean): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(DescargaModelo.CANAL) == null) {
            nm.createNotificationChannel(
                NotificationChannel(DescargaModelo.CANAL, "Preparación de la IA", NotificationManager.IMPORTANCE_LOW)
                    .apply { setShowBadge(false) }
            )
        }
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, DescargaModelo.CANAL)
        else @Suppress("DEPRECATION") Notification.Builder(this)
        return b.setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle("Preparando Gemma 4 (solo la primera vez)")
            .setContentText(if (verificando) "Verificando el modelo…" else "$pct %")
            .setProgress(100, pct, verificando)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (DescargaModelo.esDebug(this)) Log.i(TAG_DESCARGA_MODELO, "servicio recibido; solicitada=${DescargaModelo.solicitada(this)}")
        if (!DescargaModelo.solicitada(this) || DescargaModelo.pausada(this)) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        val n = notificacion(0, false)
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(DescargaModelo.ID_NOTIF, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC)
            } else {
                startForeground(DescargaModelo.ID_NOTIF, n)
            }
        } catch (e: Exception) {
            if (DescargaModelo.esDebug(this)) Log.e(TAG_DESCARGA_MODELO, "Android rechazó startForeground", e)
            DescargaModelo.programarTrabajo(this)
            stopSelf()
            return START_NOT_STICKY
        }
        // Ya hay una descarga en marcha en este mismo servicio: se deja seguir.
        // (ANTES se paraba el servicio aquí y, al salir de la app, Android
        // congelaba el proceso y la descarga quedaba detenida.)
        if (trabajando) return START_NOT_STICKY
        if (DescargaModelo.listoAhora(this)) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        if (DescargaModelo.ocupado()) {
            // La descarga la lleva un trabajo programado: el servicio la
            // mantiene en primer plano hasta que termine.
            trabajando = true
            Thread {
                while (DescargaModelo.ocupado()) Thread.sleep(2000)
                trabajando = false
                if (!DescargaModelo.listoAhora(applicationContext)) DescargaModelo.asegurar(applicationContext)
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }.start()
            return START_NOT_STICKY
        }
        trabajando = true
        if (DescargaModelo.esDebug(this)) Log.i(TAG_DESCARGA_MODELO, "descarga iniciada en primer plano")
        val nm = getSystemService(NotificationManager::class.java)
        Thread {
            val ok = DescargaModelo.ejecutar(applicationContext) { hechos, total ->
                val pct = if (total > 0) (hechos * 100 / total).toInt() else 0
                try {
                    nm.notify(DescargaModelo.ID_NOTIF, notificacion(pct, false))
                } catch (e: Exception) {
                }
            }
            trabajando = false
            if (DescargaModelo.esDebug(this)) Log.i(TAG_DESCARGA_MODELO, "descarga terminada; verificada=$ok")
            if (!ok && !DescargaModelo.listoAhora(applicationContext)) DescargaModelo.programarTrabajo(applicationContext)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }.start()
        return START_NOT_STICKY
    }

    // Android 15: límite diario de los servicios de sincronización.
    override fun onTimeout(startId: Int, fgsType: Int) {
        DescargaModelo.cancelar = true
        DescargaModelo.programarTrabajo(this)
        stopSelf()
    }
}

/** Plan B (sin servicio): continúa por tramos con JobScheduler. */
class TrabajoDescargaModelo : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        if (!DescargaModelo.solicitada(this)) return false
        Thread {
            val ok = DescargaModelo.ejecutar(applicationContext) { _, _ -> }
            val reintentar = !ok && !DescargaModelo.listoAhora(applicationContext) &&
                DescargaModelo.solicitada(applicationContext)
            jobFinished(params, reintentar)
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean {
        DescargaModelo.cancelar = true
        return true
    }
}
