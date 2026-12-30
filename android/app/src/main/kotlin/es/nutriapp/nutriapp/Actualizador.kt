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
import android.content.pm.PackageManager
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
private typealias Manifiesto = VerificacionActualizacion.Manifiesto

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

    /**
     * RA3-SEG-28: loopback http solo en compilación E2E explícita
     * (meta-data `nutriapp.actualizaciones_e2e`, generada únicamente
     * cuando el build define la URL E2E). En producción, http se
     * rechaza aunque apunte a loopback.
     */
    fun esE2EActualizaciones(c: Context): Boolean = try {
        c.packageManager.getApplicationInfo(c.packageName, PackageManager.GET_META_DATA)
            .metaData?.getBoolean("nutriapp.actualizaciones_e2e", false) ?: false
    } catch (e: Exception) {
        false
    }

    private fun urlPermitida(c: Context, u: String) =
        VerificacionActualizacion.urlPermitida(u, esE2EActualizaciones(c))

    /** Sesión creada por ESTE proceso (RA3-SEG-05). */
    @Volatile
    private var sesionEsteProceso = -1

    /** QA-13: parada limpia pedida por JobScheduler (onStopJob). */
    @Volatile
    var cancelado = false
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
    fun comprobarYa(c: Context, forzar: Boolean = false) {
        val app = c.applicationContext
        Thread { ejecutar(app, forzar) }.start()
    }

    /**
     * ACT-01: botón «Instalar ahora» de Ajustes. Si Android ya pidió
     * confirmar, se relanza ESA confirmación (nunca una sesión nueva que
     * abandone la anterior); si falta el permiso, se abre su ajuste; si
     * no, comprobación forzada que instala con la app delante.
     */
    fun instalarAhora(c: Context) {
        if (!permisoConcedido(c)) {
            abrirAjustePermiso(c)
            return
        }
        val confirmar = ReceptorInstalacion.confirmacionPendiente
        if (confirmar != null) {
            confirmar.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                c.startActivity(confirmar)
                // ACT-02: consumida; si el usuario cancela, Android
                // avisa del fallo y se limpia la sesión. No relanzarla
                // en cada resume.
                ReceptorInstalacion.confirmacionPendiente = null
                return
            } catch (e: Exception) {
                ReceptorInstalacion.confirmacionPendiente = null
            }
        }
        // RA3-SEG-05: confirmación huérfana (proceso muerto con el
        // diálogo): relanzar desde la APK local ya descargada y el
        // manifiesto persistido, reverificados enteros, sin depender
        // de la red. Solo si eso no reverifica se va a la comprobación
        // forzada de siempre.
        if (sesionHuerfana(c) && reinstalarPendienteLocal(c)) return
        comprobarYa(c, forzar = true)
    }

    /**
     * RA3-SEG-05/21: reinstala la pendiente local reverificada
     * (tamaño, SHA-256, paquete, versionCode mayor y firma). Devuelve
     * false si no hay pendiente local utilizable.
     */
    private fun reinstalarPendienteLocal(c: Context): Boolean {
        val app = c.applicationContext
        val p = prefs(app)
        val build = p.getInt("pendiente_build", 0)
        if (build <= buildInstalado(app)) return false
        val apk = File(carpeta(app), "nutriapp-$build.apk")
        if (!apk.exists()) return false
        val m = VerificacionActualizacion.Manifiesto(
            build = build,
            apk = p.getString("pendiente_apk", "") ?: "",
            tamano = p.getLong("pendiente_tamano", 0),
            sha256 = p.getString("pendiente_sha256", "") ?: "",
            firmaSha256 = p.getString("pendiente_firma", null),
        )
        Thread {
            if (!enCurso.compareAndSet(false, true)) return@Thread
            var relanzarComprobacion = false
            try {
                if (!VerificacionActualizacion.pendienteReverificada(
                        buildPendiente = m.build,
                        buildInstalado = buildInstalado(app),
                        tamanoArchivo = apk.length(),
                        tamanoManifiesto = m.tamano,
                        sha256Recalculado = sha256De(apk),
                        sha256Manifiesto = m.sha256,
                    )
                ) {
                    relanzarComprobacion = true
                } else {
                    verificarApk(app, apk, m)
                    // instalar() abandona la sesión huérfana y crea una
                    // nueva: Android vuelve a pedir confirmación.
                    instalar(app, apk, m.build)
                }
            } catch (e: Exception) {
                estado(app, "Error al relanzar la confirmación: ${e.message}")
                relanzarComprobacion = true
            } finally {
                enCurso.set(false)
            }
            if (relanzarComprobacion) comprobarYa(app, forzar = true)
        }.start()
        return true
    }

    /**
     * RA3-SEG-05: ¿la sesión registrada quedó huérfana al morir el
     * proceso con el diálogo de confirmación abierto?
     */
    fun sesionHuerfana(c: Context): Boolean {
        val p = prefs(c)
        val sesionId = p.getInt("sesion_id", -1)
        if (sesionId < 0) return false
        val existe = try {
            c.packageManager.packageInstaller.mySessions.any { it.sessionId == sesionId }
        } catch (e: Exception) {
            false
        }
        return VerificacionActualizacion.sesionHuerfana(
            necesitaConfirmar = p.getBoolean("necesita_confirmar", false),
            confirmacionEnMemoria = ReceptorInstalacion.confirmacionPendiente != null,
            sesionDeEsteProceso = sesionEsteProceso == sesionId,
            sesionExiste = existe,
        )
    }

    /** ACT-01: estado estructurado para que Ajustes muestre la verdad. */
    fun estadoActualizacion(c: Context): Map<String, Any?> {
        val p = prefs(c)
        val huerfana = sesionHuerfana(c)
        return mapOf(
            "instalada" to buildInstalado(c),
            "publicada" to p.getInt("ultima_publicada", 0),
            "permiso" to permisoConcedido(c),
            "necesitaConfirmar" to p.getBoolean("necesita_confirmar", false),
            // RA3-SEG-05/22: la confirmación persistida cuenta aunque
            // el Intent se perdiera con el proceso.
            "confirmacionPendiente" to
                (ReceptorInstalacion.confirmacionPendiente != null || huerfana),
            "sesionHuerfana" to huerfana,
            "comprobando" to enCurso.get(),
            "pendienteSalida" to (pendiente != null),
            "descargada" to (pendiente != null ||
                (p.getInt("ultima_publicada", 0) > 0 &&
                    File(carpeta(c), "nutriapp-${p.getInt("ultima_publicada", 0)}.ok").exists())),
            "ultimaComprobacion" to p.getLong("ultima_comprobacion", 0),
            "estado" to p.getString("estado", null),
        )
    }

    /** Programa una comprobación en cuanto haya red (p. ej. tras reiniciar). */
    fun comprobarConRed(c: Context, esperaMs: Long = 0) {
        val js = c.getSystemService(JobScheduler::class.java) ?: return
        val b = JobInfo.Builder(ID_INMEDIATO, ComponentName(c, TrabajoActualizacion::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
        if (esperaMs > 0) b.setMinimumLatency(esperaMs)
        js.schedule(b.build())
    }

    fun instalacionCompletada(c: Context) {
        prefs(c).edit().putInt("pendientes_seguidos", 0).apply()
        necesitaConfirmar(c, false)
        limpiarSesion(c)
    }

    /** ACT-01: olvida la sesión registrada (éxito o fallo definitivo). */
    fun limpiarSesion(c: Context) {
        ReceptorInstalacion.confirmacionPendiente = null
        sesionEsteProceso = -1
        prefs(c).edit()
            .remove("sesion_build").remove("sesion_id").remove("sesion_en")
            .apply()
    }

    /** ACT-05: backoff tras fallo de instalación (QA-13). */
    fun registrarFalloInstalacion(c: Context) {
        val p = prefs(c)
        val para = p.getInt("ultima_publicada", 0)
        val fallos = if (p.getInt("fallos_para", 0) == para) {
            p.getInt("fallos_build", 0) + 1
        } else {
            1
        }
        p.edit()
            .putInt("fallos_para", para)
            .putInt("fallos_build", fallos)
            .putLong(
                "proximo_intento",
                System.currentTimeMillis() + VerificacionActualizacion.esperaBackoffMs(fallos),
            )
            .apply()
    }

    // ---------------- Trabajo principal ----------------

    /**
     * Desde un trabajo de JobScheduler: si ya hay una descarga en marcha
     * (iniciada con la app abierta), el trabajo espera a que termine. Así
     * Android no congela el proceso al salir de la app a media descarga.
     */
    fun ejecutarOEsperar(c: Context) {
        if (enCurso.get()) {
            // QA-13: espera acotada, nunca activa sin timeout.
            val limite = System.currentTimeMillis() + 10 * 60 * 1000L
            while (enCurso.get() && System.currentTimeMillis() < limite && !cancelado) {
                Thread.sleep(1000)
            }
            return
        }
        ejecutar(c)
    }

    fun ejecutar(c: Context, forzar: Boolean = false) {
        if (!enCurso.compareAndSet(false, true)) return
        cancelado = false
        try {
            // PERF-ARQ-04: intervalo mínimo entre consultas al manifiesto
            // si ya estamos al día o hay APK lista esperando salida.
            val pPrevio = prefs(c)
            val desdeUltima =
                System.currentTimeMillis() - pPrevio.getLong("ultima_comprobacion", 0)
            val alDia = pPrevio.getInt("ultima_publicada", 0) in 1..buildInstalado(c)
            if (!forzar && desdeUltima in 0 until 10 * 60 * 1000L && (alDia || pendiente != null)) {
                return
            }
            val m = leerManifiesto(c, urlManifiesto(c)) ?: run {
                estado(c, "No se pudo consultar la última versión (sin conexión)")
                return
            }
            // QA-13: backoff solo para el build que falló; un build nuevo
            // (o corregido) se intenta en el acto.
            val p0 = prefs(c)
            if (!forzar && p0.getInt("fallos_para", 0) == m.build &&
                System.currentTimeMillis() < p0.getLong("proximo_intento", 0)
            ) {
                return
            }
            val instalada = buildInstalado(c)
            prefs(c).edit()
                .putLong("ultima_comprobacion", System.currentTimeMillis())
                .putInt("ultima_publicada", m.build)
                .apply()
            if (m.build <= instalada) {
                prefs(c).edit().putInt("fallos_build", 0).putLong("proximo_intento", 0).apply()
                limpiar(c, null)
                pendiente = null
                estado(c, "Al día: v$instalada instalada, v${m.build} publicada")
                return
            }
            // QA-13: si la instalación de este build ya falló demasiadas
            // veces, se para el bucle hasta que haya un build mayor.
            val intentos = prefs(c).getInt("intentos_${m.build}", 0)
            if (!forzar && intentos >= VerificacionActualizacion.MAX_INTENTOS_INSTALACION) {
                estado(c, "v${m.build}: instalación detenida tras $intentos intentos fallidos")
                return
            }
            val apk = descargar(c, m)
            // QA-10: paquete, versionCode y certificado antes de instalar.
            verificarApk(c, apk, m)
            // RA3-SEG-21: manifiesto persistido para reverificar la
            // pendiente al salir sin fiarse de la memoria del proceso.
            prefs(c).edit()
                .putInt("pendiente_build", m.build)
                .putString("pendiente_apk", m.apk)
                .putLong("pendiente_tamano", m.tamano)
                .putString("pendiente_sha256", m.sha256)
                .putString("pendiente_firma", m.firmaSha256)
                .apply()
            if (!c.packageManager.canRequestPackageInstalls()) {
                estado(c, "v${m.build} descargada; falta el permiso «Instalar apps desconocidas» para NUTRIAPP")
                pedirPermisoUnaVez(c, m.build)
                return
            }
            if (ReceptorInstalacion.confirmacionPendiente != null) {
                // ACT-01: ya hay diálogo de Android esperando el toque;
                // crear otra sesión abandonaría la que lo respalda.
                estado(c, "v${m.build}: esperando tu confirmación en el aviso de Android")
            } else if (enPrimerPlano && (forzar || prefs(c).getBoolean("necesita_confirmar", false))) {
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
            // QA-13: registra el fallo y programa el backoff.
            val p = prefs(c)
            val para = p.getInt("ultima_publicada", 0)
            val fallos = if (p.getInt("fallos_para", 0) == para) {
                p.getInt("fallos_build", 0) + 1
            } else {
                1
            }
            p.edit()
                .putInt("fallos_para", para)
                .putInt("fallos_build", fallos)
                .putLong(
                    "proximo_intento",
                    System.currentTimeMillis() + VerificacionActualizacion.esperaBackoffMs(fallos),
                )
                .apply()
            estado(c, "Error: ${e.javaClass.simpleName} ${e.message ?: ""}")
        } finally {
            enCurso.set(false)
        }
    }

    /** Al salir de la app: instala la versión que estaba esperando. */
    fun alSalir(c: Context) {
        // ACT-01: el diálogo de confirmación también pausa la actividad;
        // eso no es «salir de la app» ni debe relanzar la instalación.
        if (ReceptorInstalacion.confirmacionPendiente != null) return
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
                // RA3-SEG-21: reverificar entera antes de instalar al
                // salir (tamaño, SHA-256 completo, paquete, versionCode
                // mayor que el instalado y firma). Antes se instalaba
                // el archivo en memoria sin volver a mirarlo.
                val p = prefs(app)
                val build = buildDeArchivo(apk)
                val m = VerificacionActualizacion.Manifiesto(
                    build = p.getInt("pendiente_build", 0),
                    apk = p.getString("pendiente_apk", "") ?: "",
                    tamano = p.getLong("pendiente_tamano", 0),
                    sha256 = p.getString("pendiente_sha256", "") ?: "",
                    firmaSha256 = p.getString("pendiente_firma", null),
                )
                if (m.build != build ||
                    !VerificacionActualizacion.pendienteReverificada(
                        buildPendiente = m.build,
                        buildInstalado = buildInstalado(app),
                        tamanoArchivo = if (apk.exists()) apk.length() else -1,
                        tamanoManifiesto = m.tamano,
                        sha256Recalculado = if (apk.exists()) sha256De(apk) else null,
                        sha256Manifiesto = m.sha256,
                    )
                ) {
                    estado(app, "v$build no se instala al salir: no reverifica")
                    return@Thread
                }
                if (!permisoConcedido(app)) {
                    estado(app, "v$build lista; falta el permiso de instalación")
                    return@Thread
                }
                verificarApk(app, apk, m)
                instalar(app, apk, build)
            } catch (e: Exception) {
                estado(app, "Error al instalar: ${e.message}")
            }
        }.start()
    }

    // ---------------- Detalles ----------------

    private fun leerManifiesto(c: Context, url: String): Manifiesto? = try {
        if (!urlPermitida(c, url)) null else {
            val con = abrirSiguiendoRedirecciones(c, url)
            try {
                if (con.responseCode != 200) null else {
                    // QA-12: manifiesto leído con cota de tamaño.
                    val bytes = leerConCota(con, VerificacionActualizacion.MAX_MANIFIESTO_BYTES)
                    val j = JSONObject(String(bytes, Charsets.UTF_8))
                    VerificacionActualizacion.validarManifiesto(
                        build = j.optInt("build", 0),
                        apk = j.optString("apk").ifBlank { null },
                        tamano = j.optLong("tamano", 0),
                        sha256 = j.optString("sha256").ifBlank { null },
                        firmaSha256 = j.optString("firma_sha256").ifBlank { null },
                        manifiestoLoopback = esE2EActualizaciones(c) &&
                            VerificacionActualizacion.esLoopback(url),
                    )
                }
            } finally {
                con.disconnect()
            }
        }
    } catch (e: Exception) {
        null
    }

    /** Lee el cuerpo entero abortando si supera [cota] bytes (QA-12). */
    private fun leerConCota(con: HttpURLConnection, cota: Int): ByteArray {
        val salida = java.io.ByteArrayOutputStream()
        con.inputStream.use { entrada ->
            val buf = ByteArray(8192)
            while (true) {
                val n = entrada.read(buf)
                if (n < 0) break
                if (salida.size() + n > cota) throw IllegalStateException("respuesta demasiado grande")
                salida.write(buf, 0, n)
            }
        }
        return salida.toByteArray()
    }

    private fun abrir(url: String, desde: Long = 0): HttpURLConnection {
        val con = URL(url).openConnection() as HttpURLConnection
        // QA-10: redirecciones manuales para revalidar el host en cada salto.
        con.instanceFollowRedirects = false
        con.connectTimeout = 20000
        con.readTimeout = 60000
        con.setRequestProperty("User-Agent", "NUTRIAPP")
        con.setRequestProperty("Cache-Control", "no-cache")
        if (desde > 0) con.setRequestProperty("Range", "bytes=$desde-")
        return con
    }

    /**
     * Abre [url] siguiendo como mucho MAX_REDIRECCIONES saltos, exigiendo
     * urlPermitida en cada destino (QA-10). Devuelve la conexión final sin
     * leer; el llamante la desconecta.
     */
    private fun abrirSiguiendoRedirecciones(
        c: Context,
        url: String,
        desde: Long = 0,
    ): HttpURLConnection {
        var actual = url
        repeat(VerificacionActualizacion.MAX_REDIRECCIONES + 1) {
            if (!urlPermitida(c, actual)) throw IllegalStateException("host no permitido: $actual")
            val con = abrir(actual, desde)
            val codigo = con.responseCode
            if (codigo in 301..308 && codigo != 304) {
                val destino = con.getHeaderField("Location")
                    ?: throw IllegalStateException("redirección sin destino")
                con.disconnect()
                actual = URL(URL(actual), destino).toString()
            } else {
                return con
            }
        }
        throw IllegalStateException("demasiadas redirecciones")
    }

    /** Huella SHA-256 del certificado firmante de un paquete. */
    private fun huellaCertificado(firmas: Array<android.content.pm.Signature>?): String? {
        val firma = firmas?.firstOrNull() ?: return null
        return MessageDigest.getInstance("SHA-256").digest(firma.toByteArray())
            .joinToString("") { "%02x".format(it) }
    }

    /**
     * QA-10: antes de instalar, la APK descargada debe ser este paquete,
     * con versionCode igual al build del manifiesto y mayor que el
     * instalado, firmada con el mismo certificado que la app instalada y,
     * si el manifiesto declara firma_sha256, también con esa huella.
     */
    private fun verificarApk(c: Context, archivo: File, m: Manifiesto) {
        val pm = c.packageManager
        val flags = PackageManager.GET_SIGNING_CERTIFICATES
        val infoApk = pm.getPackageArchiveInfo(archivo.absolutePath, flags)
            ?: throw IllegalStateException("APK ilegible: no se instala")
        if (infoApk.packageName != c.packageName) {
            throw IllegalStateException("paquete distinto (${infoApk.packageName}): no se instala")
        }
        if (infoApk.longVersionCode.toInt() != m.build || m.build <= buildInstalado(c)) {
            throw IllegalStateException("versionCode incoherente (${infoApk.longVersionCode}): no se instala")
        }
        val huellaApk = huellaCertificado(infoApk.signingInfo?.apkContentsSigners)
            ?: throw IllegalStateException("APK sin firma: no se instala")
        val instalada = pm.getPackageInfo(c.packageName, flags)
        val huellaInstalada = huellaCertificado(instalada.signingInfo?.apkContentsSigners)
        if (huellaInstalada != null && huellaApk != huellaInstalada) {
            throw IllegalStateException("certificado distinto del instalado: no se instala")
        }
        if (m.firmaSha256 != null && huellaApk != m.firmaSha256) {
            throw IllegalStateException("certificado distinto del manifiesto: no se instala")
        }
    }

    fun buildInstalado(c: Context): Int =
        c.packageManager.getPackageInfo(c.packageName, 0).longVersionCode.toInt()

    private fun carpeta(c: Context) = File(c.filesDir, "actualizacion").apply { mkdirs() }

    private fun buildDeArchivo(f: File): Int =
        Regex("nutriapp-(\\d+)\\.apk").find(f.name)?.groupValues?.get(1)?.toInt() ?: 0

    private fun limpiar(c: Context, vararg conservar: File?) {
        val archivos = carpeta(c).listFiles()?.toList() ?: return
        val borrar = VerificacionActualizacion.archivosABorrar(
            existentes = archivos.map { it.absolutePath },
            conservar = conservar.filterNotNull().map { it.absolutePath },
        ).toSet()
        archivos.forEach { if (it.absolutePath in borrar) it.delete() }
    }

    private fun descargar(c: Context, m: Manifiesto): File {
        val destino = File(carpeta(c), "nutriapp-${m.build}.apk")
        val marca = File(carpeta(c), "nutriapp-${m.build}.ok")
        if (destino.exists() && marca.exists() && destino.length() == m.tamano) {
            // PERF-ARQ-04: marca v2 con mtime/tamaño intactos = mismo
            // archivo ya hasheado; sin re-hash de ~136 MB por comprobación.
            if (VerificacionActualizacion.marcaApkSinRehash(
                    marca = runCatching { marca.readText() }.getOrNull(),
                    tamanoArchivo = destino.length(),
                    mtimeArchivo = destino.lastModified(),
                    sha256Esperado = m.sha256,
                )
            ) return destino
            // QA-11: si algo cambió, rehash completo antes de reutilizar.
            if (VerificacionActualizacion.apkCacheadaValida(
                    existe = true,
                    marcaExiste = true,
                    tamanoArchivo = destino.length(),
                    tamanoEsperado = m.tamano,
                    sha256Recalculado = sha256De(destino),
                    sha256Esperado = m.sha256,
                )
            ) return destino
            destino.delete()
            marca.delete()
        }
        // ACT-03: archivo completo sin marca (corte entre descarga y
        // marca): verificar hash en vez de pedir Range desde el final,
        // que GitHub responde 416 y bloqueaba la actualización.
        if (destino.exists() && destino.length() == m.tamano) {
            if (sha256De(destino) == m.sha256) {
                marca.writeText("${m.sha256}|${destino.length()}|${destino.lastModified()}")
                return destino
            }
            destino.delete()
        }
        // ACT-04: sin espacio no se descarga a medias en bucle.
        val libre = carpeta(c).usableSpace
        if (libre in 1 until (m.tamano - destino.length() + 16L * 1024 * 1024)) {
            throw IllegalStateException("sin espacio para descargar la actualización")
        }
        // RA3-SEG-23: no borrar la APK pendiente (ni su marca) hasta
        // que la nueva descarga esté verificada; si esta falla, la
        // pendiente sigue instalable al salir.
        val conservarPendiente = pendiente?.takeIf { it != destino }
        limpiar(
            c,
            destino,
            conservarPendiente,
            conservarPendiente?.let {
                File(carpeta(c), "nutriapp-${buildDeArchivo(it)}.ok")
            },
        )
        if (destino.length() > m.tamano) destino.delete()
        estado(c, "Descargando v${m.build}…")
        var desde = destino.length()
        val con = abrirSiguiendoRedirecciones(c, m.apk, desde)
        try {
            val codigo = con.responseCode
            // QA-12: un 206 solo se acepta con Content-Range exacto.
            val anadir = codigo == 206 && desde > 0 &&
                VerificacionActualizacion.contentRangeValido(
                    con.getHeaderField("Content-Range"), desde, m.tamano,
                )
            if (codigo != 200 && codigo != 206) throw IllegalStateException("HTTP $codigo")
            if (codigo == 206 && !anadir) throw IllegalStateException("Content-Range incoherente")
            if (!anadir) desde = 0
            FileOutputStream(destino, anadir).use { salida ->
                con.inputStream.use { entrada ->
                    // QA-12: nunca se escriben más bytes que el tamaño
                    // declarado; QA-13: parada limpia si el trabajo cesa.
                    val buf = ByteArray(256 * 1024)
                    var escritos = desde
                    while (true) {
                        if (cancelado) throw IllegalStateException("descarga interrumpida; se reanudará")
                        val n = entrada.read(buf)
                        if (n < 0) break
                        escritos += n
                        if (escritos > m.tamano) {
                            throw IllegalStateException("descarga mayor que el manifiesto: descartada")
                        }
                        salida.write(buf, 0, n)
                    }
                }
            }
        } finally {
            con.disconnect()
        }
        if (destino.length() != m.tamano) {
            throw IllegalStateException("descarga incompleta (${destino.length()}/${m.tamano}); se reanudará")
        }
        val hex = sha256De(destino)
        if (hex != m.sha256) {
            destino.delete()
            throw IllegalStateException("huella SHA-256 distinta: descarga descartada")
        }
        marca.writeText("$hex|${destino.length()}|${destino.lastModified()}")
        // Verificada la nueva: ahora sí fuera las demás (SEG-23).
        limpiar(c, destino, marca)
        return destino
    }

    private fun sha256De(archivo: File): String {
        val md = MessageDigest.getInstance("SHA-256")
        archivo.inputStream().use { e ->
            val buf = ByteArray(1 shl 20)
            while (true) {
                val n = e.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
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
        // RA3-SEG-21: nunca instalar un build no mayor que el instalado.
        if (build <= buildInstalado(c)) return
        val pi = c.packageManager.packageInstaller
        // ACT-01: si ya hay sesión viva y reciente de ESTE build, es la
        // que respalda el diálogo «Actualizar» de Android: no abandonarla
        // ni crear otra (el botón quedaba muerto). Solo se cancelan
        // sesiones de otros builds o caducadas.
        val pSes = prefs(c)
        val sesionId = pSes.getInt("sesion_id", -1)
        val edad = System.currentTimeMillis() - pSes.getLong("sesion_en", 0)
        val existe = pi.mySessions.any { it.sessionId == sesionId }
        // RA3-SEG-05: huérfana (proceso muerto con el diálogo) se
        // abandona abajo y se crea sesión nueva que relance la
        // confirmación; la vigente de este proceso no se toca.
        if (!sesionHuerfana(c) && VerificacionActualizacion.sesionVigente(
                build, pSes.getInt("sesion_build", 0), existe, edad,
            )
        ) {
            estado(c, "v$build: esperando tu confirmación en el aviso de Android")
            return
        }
        pi.mySessions.forEach { s ->
            try {
                pi.abandonSession(s.sessionId)
            } catch (e: Exception) {
            }
        }
        // QA-13/ACT-02: cuenta solo sesiones nuevas; reencontrar la
        // vigente no quema intentos hasta detener la actualización.
        val clave = "intentos_$build"
        prefs(c).edit().putInt(clave, prefs(c).getInt(clave, 0) + 1).apply()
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
        sesionEsteProceso = id
        prefs(c).edit()
            .putInt("sesion_build", build)
            .putInt("sesion_id", id)
            .putLong("sesion_en", System.currentTimeMillis())
            .apply()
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

    override fun onStopJob(params: JobParameters): Boolean {
        // QA-13: el hilo en curso se detiene en el siguiente bloque en vez
        // de seguir tras onStopJob; Android reprograma el trabajo.
        Actualizador.cancelado = true
        return true
    }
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
                Actualizador.estado(context, "Android pide confirmar la actualización (solo la primera vez)")
                Actualizador.necesitaConfirmar(context, true)
                if (confirmar != null) {
                    confirmar.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    // ACT-02: guardar SIEMPRE la confirmación, también en
                    // segundo plano: con la sesión protegida ya no habrá
                    // un segundo aviso que la recree, y onResume la
                    // mostrará al abrir la app.
                    confirmacionPendiente = confirmar
                    if (Actualizador.enPrimerPlano) {
                        try {
                            context.startActivity(confirmar)
                            confirmacionPendiente = null
                            return
                        } catch (e: Exception) {
                        }
                    }
                }
            }
            PackageInstaller.STATUS_SUCCESS -> {
                Actualizador.instalacionCompletada(context)
                Actualizador.estado(context, "Actualización instalada")
            }
            else -> {
                Actualizador.limpiarSesion(context)
                Actualizador.necesitaConfirmar(context, false)
                // ACT-05: fallo/cancelación con backoff, no reintento
                // inmediato en cada apertura ni diálogo en bucle.
                Actualizador.registrarFalloInstalacion(context)
                Actualizador.estado(context, "Instalación fallida ($estado): $mensaje")
            }
        }
    }
}
