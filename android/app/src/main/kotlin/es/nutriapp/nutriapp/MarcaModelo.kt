package es.nutriapp.nutriapp

import java.io.File

/**
 * Marca de modelo verificado: SHA-256|tamaño|mtime.
 * El formato legado (solo la huella) se acepta para no redescargar.
 */
data class MarcaModelo(
    val sha256: String,
    val tamano: Long?,
    val mtimeMs: Long?,
) {
    fun serializar(): String =
        if (tamano == null || mtimeMs == null) sha256 else "$sha256|$tamano|$mtimeMs"

    fun coincideSinRehash(shaEsperado: String, tamanoArchivo: Long, mtimeArchivoMs: Long): Boolean {
        // IA-07: marca legada sin tamaño/mtime exige re-hash una vez.
        if (tamano == null || mtimeMs == null) return false
        if (!sha256.equals(shaEsperado, ignoreCase = true)) return false
        if (tamano != null && tamano != tamanoArchivo) return false
        if (mtimeMs != null && mtimeMs != mtimeArchivoMs) return false
        return true
    }

    fun requiereRehash(tamanoArchivo: Long, mtimeArchivoMs: Long): Boolean {
        if (tamano == null || mtimeMs == null) return true // IA-07
        if (tamano != null && tamano != tamanoArchivo) return true
        if (mtimeMs != null && mtimeMs != mtimeArchivoMs) return true
        return false
    }

    companion object {
        fun parsear(texto: String): MarcaModelo? {
            val t = texto.trim()
            if (t.isEmpty()) return null
            val p = t.split('|')
            if (p.size == 1) return MarcaModelo(p[0].lowercase(), null, null)
            if (p.size != 3) return null
            val tam = p[1].toLongOrNull() ?: return null
            val mtime = p[2].toLongOrNull() ?: return null
            return MarcaModelo(p[0].lowercase(), tam, mtime)
        }

        fun leer(archivo: File): MarcaModelo? = try {
            if (!archivo.exists()) null else parsear(archivo.readText())
        } catch (_: Exception) {
            null
        }

        fun escribir(archivo: File, sha: String, tamano: Long, mtimeMs: Long) {
            archivo.writeText(MarcaModelo(sha.lowercase(), tamano, mtimeMs).serializar())
        }
    }
}
