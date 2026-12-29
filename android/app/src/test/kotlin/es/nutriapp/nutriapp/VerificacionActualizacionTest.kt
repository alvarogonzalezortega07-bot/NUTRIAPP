package es.nutriapp.nutriapp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * QA-14: tests JVM del actualizador (antes 0 tests Kotlin).
 * Cubren QA-10 (host fijado y firma obligatoria), QA-12 (cotas y
 * Content-Range) y QA-13 (backoff).
 */
class VerificacionActualizacionTest {

    private val sha = "a".repeat(64)
    private val firma = "b".repeat(64)
    private val apkGithub =
        "https://github.com/alvarogonzalezortega07-bot/NUTRIAPP-actualizaciones/releases/download/actual/app-release.apk"

    @Test
    fun `QA-10 solo hosts fijados por https`() {
        assertTrue(VerificacionActualizacion.urlPermitida(apkGithub))
        assertTrue(
            VerificacionActualizacion.urlPermitida(
                "https://release-assets.githubusercontent.com/x/app.apk",
            ),
        )
        assertFalse(VerificacionActualizacion.urlPermitida("https://evil.example/app.apk"))
        assertFalse(VerificacionActualizacion.urlPermitida("https://github.com.evil.example/app.apk"))
        assertFalse(VerificacionActualizacion.urlPermitida("http://github.com/app.apk"))
        assertFalse(VerificacionActualizacion.urlPermitida("https://user@github.com/app.apk"))
        // Loopback solo para el servidor E2E.
        assertTrue(VerificacionActualizacion.urlPermitida("http://10.0.2.2:8765/nutriapp-1.apk"))
        assertFalse(VerificacionActualizacion.urlPermitida("http://192.168.1.5/app.apk"))
    }

    @Test
    fun `QA-10 manifiesto de produccion exige firma_sha256`() {
        assertNull(
            VerificacionActualizacion.validarManifiesto(
                364, apkGithub, 1000, sha, null, manifiestoLoopback = false,
            ),
        )
        assertNotNull(
            VerificacionActualizacion.validarManifiesto(
                364, apkGithub, 1000, sha, firma, manifiestoLoopback = false,
            ),
        )
        // En loopback (E2E) la firma la garantiza la comparación con el
        // certificado instalado; el campo puede faltar.
        assertNotNull(
            VerificacionActualizacion.validarManifiesto(
                364, "http://10.0.2.2:8765/nutriapp-364.apk", 1000, sha, null,
                manifiestoLoopback = true,
            ),
        )
    }

    @Test
    fun `QA-12 cotas de tamano y huellas`() {
        assertNull(
            VerificacionActualizacion.validarManifiesto(
                364, apkGithub, 0, sha, firma, manifiestoLoopback = false,
            ),
        )
        assertNull(
            VerificacionActualizacion.validarManifiesto(
                364, apkGithub, VerificacionActualizacion.MAX_APK_BYTES + 1, sha, firma,
                manifiestoLoopback = false,
            ),
        )
        assertNull(
            VerificacionActualizacion.validarManifiesto(
                0, apkGithub, 1000, sha, firma, manifiestoLoopback = false,
            ),
        )
        assertNull(
            VerificacionActualizacion.validarManifiesto(
                364, apkGithub, 1000, "xyz", firma, manifiestoLoopback = false,
            ),
        )
        assertNull(
            VerificacionActualizacion.validarManifiesto(
                364, apkGithub, 1000, sha, "corta", manifiestoLoopback = false,
            ),
        )
    }

    @Test
    fun `QA-12 content-range exacto`() {
        assertTrue(VerificacionActualizacion.contentRangeValido("bytes 100-999/1000", 100, 1000))
        assertTrue(VerificacionActualizacion.contentRangeValido("bytes 100-999/*", 100, 1000))
        assertFalse(VerificacionActualizacion.contentRangeValido("bytes 0-999/1000", 100, 1000))
        assertFalse(VerificacionActualizacion.contentRangeValido("bytes 100-999/2000", 100, 1000))
        assertFalse(VerificacionActualizacion.contentRangeValido("bytes 100-1000/1000", 100, 1000))
        assertFalse(VerificacionActualizacion.contentRangeValido(null, 100, 1000))
        assertFalse(VerificacionActualizacion.contentRangeValido("basura", 100, 1000))
    }

    @Test
    fun `QA-11 apk cacheada exige rehash coincidente, la marca no basta`() {
        val sha = "a".repeat(64)
        val otra = "b".repeat(64)
        // Marca .ok + tamaño correcto + rehash coincidente: reutilizable.
        assertTrue(
            VerificacionActualizacion.apkCacheadaValida(
                existe = true, marcaExiste = true,
                tamanoArchivo = 1000, tamanoEsperado = 1000,
                sha256Recalculado = sha, sha256Esperado = sha,
            ),
        )
        // Marca .ok pero el archivo cambió (rehash distinto): NO vale.
        assertFalse(
            VerificacionActualizacion.apkCacheadaValida(
                existe = true, marcaExiste = true,
                tamanoArchivo = 1000, tamanoEsperado = 1000,
                sha256Recalculado = otra, sha256Esperado = sha,
            ),
        )
        // Sin rehash (null) nunca vale, aunque haya marca.
        assertFalse(
            VerificacionActualizacion.apkCacheadaValida(
                existe = true, marcaExiste = true,
                tamanoArchivo = 1000, tamanoEsperado = 1000,
                sha256Recalculado = null, sha256Esperado = sha,
            ),
        )
        assertFalse(
            VerificacionActualizacion.apkCacheadaValida(
                existe = true, marcaExiste = false,
                tamanoArchivo = 1000, tamanoEsperado = 1000,
                sha256Recalculado = sha, sha256Esperado = sha,
            ),
        )
        assertFalse(
            VerificacionActualizacion.apkCacheadaValida(
                existe = true, marcaExiste = true,
                tamanoArchivo = 999, tamanoEsperado = 1000,
                sha256Recalculado = sha, sha256Esperado = sha,
            ),
        )
    }

    @Test
    fun `PERF-ARQ-04 marca v2 sin rehash solo si mtime y tamano intactos`() {
        val sha = "a".repeat(64)
        val marca = "$sha|1000|123456"
        assertTrue(
            VerificacionActualizacion.marcaApkSinRehash(marca, 1000, 123456, sha),
        )
        assertFalse(
            VerificacionActualizacion.marcaApkSinRehash(marca, 1000, 999999, sha),
        )
        assertFalse(
            VerificacionActualizacion.marcaApkSinRehash(marca, 999, 123456, sha),
        )
        assertFalse(
            VerificacionActualizacion.marcaApkSinRehash(sha, 1000, 123456, sha),
        )
        assertFalse(
            VerificacionActualizacion.marcaApkSinRehash(null, 1000, 123456, sha),
        )
    }

    @Test
    fun `QA-13 backoff exponencial con tope`() {
        assertEquals(0L, VerificacionActualizacion.esperaBackoffMs(0))
        assertEquals(5 * 60 * 1000L, VerificacionActualizacion.esperaBackoffMs(1))
        assertEquals(10 * 60 * 1000L, VerificacionActualizacion.esperaBackoffMs(2))
        assertEquals(20 * 60 * 1000L, VerificacionActualizacion.esperaBackoffMs(3))
        assertEquals(6 * 60 * 60 * 1000L, VerificacionActualizacion.esperaBackoffMs(50))
    }

    @Test
    fun `ACT-01 sesion vigente del mismo build no se abandona`() {
        // La sesion que respalda el dialogo Actualizar sigue viva.
        assertTrue(VerificacionActualizacion.sesionVigente(364, 364, true, 60_000))
        // Otro build, sesion muerta o caducada: se puede recrear.
        assertFalse(VerificacionActualizacion.sesionVigente(365, 364, true, 60_000))
        assertFalse(VerificacionActualizacion.sesionVigente(364, 364, false, 60_000))
        assertFalse(
            VerificacionActualizacion.sesionVigente(
                364, 364, true, VerificacionActualizacion.SESION_VIGENTE_MS + 1,
            ),
        )
    }
}
