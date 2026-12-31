package es.nutriapp.nutriapp

import java.net.URI

/**
 * Reglas puras del actualizador (QA-10…QA-13), sin Android, para poder
 * probarlas con tests JVM en `android/app/src/test`.
 *
 * QA-10: el manifiesto solo se acepta desde hosts fijados (GitHub y su CDN
 * de releases) y cada redirección se revalida; la APK debe declarar la
 * huella del certificado firmante (`firma_sha256`) salvo en el servidor
 * local de pruebas E2E, donde manda la comparación con el certificado ya
 * instalado. QA-12: cotas de tamaño. QA-13: backoff por build.
 */
object VerificacionActualizacion {

    /** Hosts desde los que se aceptan manifiesto y APK en producción. */
    val HOSTS_PERMITIDOS = setOf(
        "github.com",
        "objects.githubusercontent.com",
        "release-assets.githubusercontent.com",
    )

    /** Cota del manifiesto version.json (QA-12): hoy ocupa <1 KiB. */
    const val MAX_MANIFIESTO_BYTES = 64 * 1024

    /** Cota absoluta de la APK (QA-12): hoy ~136 MB; margen amplio. */
    const val MAX_APK_BYTES = 600L * 1024 * 1024

    /** Máximo de redirecciones seguidas, revalidando el host en cada salto. */
    const val MAX_REDIRECCIONES = 5

    /** Intentos de instalación por build antes de parar el bucle (QA-13). */
    const val MAX_INTENTOS_INSTALACION = 5

    /**
     * ACT-01: una sesión de PackageInstaller del mismo build, aún viva y
     * reciente, NO se abandona ni se recrea. Abandonarla mientras Android
     * muestra su diálogo «Actualizar» deja el botón muerto: era el fallo
     * al pasar de 0.1.363 a 0.1.364 (onResume relanzaba la comprobación y
     * `instalar()` abandonaba la sesión que respaldaba la confirmación).
     */
    const val SESION_VIGENTE_MS = 30 * 60 * 1000L

    fun sesionVigente(build: Int, sesionBuild: Int, sesionExiste: Boolean, edadMs: Long): Boolean =
        sesionExiste && build > 0 && sesionBuild == build && edadMs in 0..SESION_VIGENTE_MS

    /**
     * RA3-SEG-05: sesión registrada y aún viva en PackageInstaller, con
     * confirmación exigida, pero sin Intent de confirmación en memoria
     * ni sesión creada por este proceso = el proceso murió con el
     * diálogo abierto. Esa sesión no se puede reabrir (el Intent se
     * perdió): hay que abandonarla y crear una nueva para que Android
     * vuelva a pedir confirmación, en vez de dejar «Instalar ahora»
     * muerto hasta caducar la sesión (30 min).
     */
    fun sesionHuerfana(
        necesitaConfirmar: Boolean,
        confirmacionEnMemoria: Boolean,
        sesionDeEsteProceso: Boolean,
        sesionExiste: Boolean,
    ): Boolean =
        necesitaConfirmar && !confirmacionEnMemoria &&
            !sesionDeEsteProceso && sesionExiste

    /**
     * RA3-SEG-21: la APK pendiente solo se instala al salir si el
     * manifiesto persistido sigue describiéndola entera: build mayor
     * que el instalado, tamaño exacto y SHA-256 recalculado igual.
     */
    fun pendienteReverificada(
        buildPendiente: Int,
        buildInstalado: Int,
        tamanoArchivo: Long,
        tamanoManifiesto: Long,
        sha256Recalculado: String?,
        sha256Manifiesto: String?,
    ): Boolean =
        buildPendiente > buildInstalado && tamanoArchivo == tamanoManifiesto &&
            esHex64(sha256Recalculado) && esHex64(sha256Manifiesto) &&
            sha256Recalculado!!.lowercase() == sha256Manifiesto!!.lowercase()

    /**
     * RA3-SEG-23: al descargar una versión nueva no se borra la APK
     * pendiente de instalar (ni su marca `.ok`) hasta que la nueva
     * esté verificada; si la descarga falla, la pendiente sigue
     * instalable al salir.
     */
    fun archivosABorrar(
        existentes: Collection<String>,
        conservar: Collection<String>,
    ): List<String> {
        val quedan = conservar.toSet()
        return existentes.filter { it !in quedan }
    }

    private val HEX64 = Regex("^[0-9a-f]{64}$")

    fun esHex64(s: String?): Boolean = s != null && HEX64.matches(s.lowercase())

    /** Servidor local de pruebas E2E (emulador/dispositivo), nunca producción. */
    fun esLoopback(url: String): Boolean {
        val host = try {
            URI(url).host
        } catch (e: Exception) {
            null
        } ?: return false
        return host == "127.0.0.1" || host == "localhost" || host == "10.0.2.2"
    }

    /**
     * URL aceptable para manifiesto/APK (QA-10 + RA3-SEG-28): https con
     * host fijado, puerto ausente o 443, sin credenciales ni fragmento.
     * Http hacia loopback SOLO si la compilación es E2E explícita
     * ([permitirLoopback], meta-data generada solo en ese build): en
     * producción una URL http, aunque apunte a 127.0.0.1/10.0.2.2, se
     * rechaza, también como destino de una redirección.
     */
    fun urlPermitida(url: String, permitirLoopback: Boolean = false): Boolean {
        val uri = try {
            URI(url)
        } catch (e: Exception) {
            return false
        }
        val host = uri.host ?: return false
        if (uri.userInfo != null || uri.fragment != null) return false
        return when (uri.scheme) {
            "https" -> host in HOSTS_PERMITIDOS && (uri.port == -1 || uri.port == 443)
            "http" -> permitirLoopback && esLoopback(url)
            else -> false
        }
    }

    /** Datos del manifiesto ya validados. */
    data class Manifiesto(
        val build: Int,
        val apk: String,
        val tamano: Long,
        val sha256: String,
        val firmaSha256: String?,
    )

    /**
     * Valida los campos del manifiesto (QA-10/QA-12). Devuelve null si algo
     * no cuadra: build positivo, tamaño dentro de cota, huellas hex de 64 y
     * URL de APK permitida. Fuera de loopback, `firma_sha256` es obligatoria.
     */
    fun validarManifiesto(
        build: Int,
        apk: String?,
        tamano: Long,
        sha256: String?,
        firmaSha256: String?,
        manifiestoLoopback: Boolean,
    ): Manifiesto? {
        if (build <= 0) return null
        if (apk == null || !urlPermitida(apk, manifiestoLoopback)) return null
        if (tamano <= 0 || tamano > MAX_APK_BYTES) return null
        if (!esHex64(sha256)) return null
        if (firmaSha256 != null && !esHex64(firmaSha256)) return null
        if (!manifiestoLoopback && firmaSha256 == null) return null
        return Manifiesto(build, apk, tamano, sha256!!.lowercase(), firmaSha256?.lowercase())
    }

    /**
     * Valida la cabecera Content-Range de una respuesta 206 (QA-12): el
     * inicio debe ser exactamente lo ya descargado y el total, si viene,
     * debe ser el tamaño del manifiesto. Formato: `bytes inicio-fin/total`.
     */
    fun contentRangeValido(cabecera: String?, desde: Long, tamanoTotal: Long): Boolean {
        if (cabecera == null) return false
        val m = Regex("^bytes (\\d+)-(\\d+)/(\\d+|\\*)$").matchEntire(cabecera.trim()) ?: return false
        val inicio = m.groupValues[1].toLongOrNull() ?: return false
        val fin = m.groupValues[2].toLongOrNull() ?: return false
        if (inicio != desde || fin < inicio || fin >= tamanoTotal) return false
        val total = m.groupValues[3]
        return total == "*" || total.toLongOrNull() == tamanoTotal
    }

    /**
     * QA-11: la APK cacheada solo se reutiliza si existe, tiene marca
     * `.ok`, el tamaño cuadra Y el SHA-256 RECALCULADO ahora coincide
     * con el manifiesto. La marca sola nunca basta: [sha256Recalculado]
     * debe venir de re-hashear el archivo en esta comprobación.
     */
    fun apkCacheadaValida(
        existe: Boolean,
        marcaExiste: Boolean,
        tamanoArchivo: Long,
        tamanoEsperado: Long,
        sha256Recalculado: String?,
        sha256Esperado: String,
    ): Boolean =
        existe && marcaExiste && tamanoArchivo == tamanoEsperado &&
            esHex64(sha256Recalculado) &&
            sha256Recalculado!!.lowercase() == sha256Esperado.lowercase()

    /**
     * PERF-ARQ-04: la marca `.ok` v2 guarda `sha|tamano|mtime` tras el
     * hash completo; si tamaño y mtime no cambiaron, el archivo es el
     * mismo que se hasheó y no se re-hashean ~136 MB en cada
     * comprobación. Cualquier cambio de mtime/tamaño exige rehash
     * (QA-11 sigue aplicando entonces). La verificación de paquete,
     * versionCode y certificado se hace siempre antes de instalar.
     */
    fun marcaApkSinRehash(
        marca: String?,
        tamanoArchivo: Long,
        mtimeArchivo: Long,
        sha256Esperado: String,
    ): Boolean {
        val partes = marca?.trim()?.split("|") ?: return false
        if (partes.size != 3) return false
        return esHex64(partes[0]) &&
            partes[0].lowercase() == sha256Esperado.lowercase() &&
            partes[1].toLongOrNull() == tamanoArchivo &&
            partes[2].toLongOrNull() == mtimeArchivo
    }

    /**
     * Backoff exponencial por build (QA-13): 5 min, 10, 20, 40… con tope
     * de 6 h. [fallos] es el número de fallos seguidos de ese build.
     */
    fun esperaBackoffMs(fallos: Int): Long {
        if (fallos <= 0) return 0
        val base = 5 * 60 * 1000L
        val tope = 6 * 60 * 60 * 1000L
        var espera = base
        repeat(fallos - 1) { espera = minOf(espera * 2, tope) }
        return minOf(espera, tope)
    }
}
