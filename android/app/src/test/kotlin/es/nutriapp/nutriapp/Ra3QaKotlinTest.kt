package es.nutriapp.nutriapp

import java.io.File
import java.util.Calendar
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * RA3-QA: cobertura Kotlin ampliada (antes 12 tests). Solo lógica pura:
 * marca de modelo, verificación de actualización y próximo aviso.
 */
class Ra3QaKotlinTest {
    private val sha = "a".repeat(64)

    @Test
    fun marcaModeloRoundTripYLegado() {
        val m = MarcaModelo(sha, 123L, 456L)
        assertEquals(m, MarcaModelo.parsear(m.serializar()))
        val legado = MarcaModelo.parsear(sha.uppercase())
        assertEquals(sha, legado?.sha256)
        assertNull(legado?.tamano)
        assertNull(MarcaModelo.parsear(""))
        assertNull(MarcaModelo.parsear("$sha|no-numero|1"))
        assertNull(MarcaModelo.parsear("$sha|1"))
    }

    @Test
    fun marcaModeloCoincideSinRehashExigeTodo() {
        val m = MarcaModelo(sha, 10L, 20L)
        assertTrue(m.coincideSinRehash(sha.uppercase(), 10L, 20L))
        assertFalse(m.coincideSinRehash(sha, 11L, 20L))
        assertFalse(m.coincideSinRehash(sha, 10L, 21L))
        assertFalse(m.coincideSinRehash("b".repeat(64), 10L, 20L))
        // Legado sin tamaño/mtime: siempre rehash una vez.
        assertFalse(MarcaModelo(sha, null, null).coincideSinRehash(sha, 10L, 20L))
        assertTrue(MarcaModelo(sha, null, null).requiereRehash(10L, 20L))
        assertFalse(m.requiereRehash(10L, 20L))
    }

    @Test
    fun marcaModeloArchivo() {
        val f = File.createTempFile("marca", ".txt")
        try {
            assertNull(MarcaModelo.leer(File(f.parent, "no-existe-ra3.txt")))
            MarcaModelo.escribir(f, sha.uppercase(), 7L, 8L)
            assertEquals(MarcaModelo(sha, 7L, 8L), MarcaModelo.leer(f))
        } finally {
            f.delete()
        }
    }

    @Test
    fun sesionVigenteLimites() {
        val v = VerificacionActualizacion
        assertTrue(v.sesionVigente(366, 366, true, 0L))
        assertTrue(v.sesionVigente(366, 366, true, v.SESION_VIGENTE_MS))
        assertFalse(v.sesionVigente(366, 366, true, v.SESION_VIGENTE_MS + 1))
        assertFalse(v.sesionVigente(366, 365, true, 0L))
        assertFalse(v.sesionVigente(366, 366, false, 0L))
        assertFalse(v.sesionVigente(0, 0, true, 0L))
        assertFalse(v.sesionVigente(366, 366, true, -1L))
    }

    @Test
    fun contentRangeExacto() {
        val v = VerificacionActualizacion
        assertTrue(v.contentRangeValido("bytes 100-199/1000", 100L, 1000L))
        assertTrue(v.contentRangeValido("bytes 100-999/*", 100L, 1000L))
        assertFalse(v.contentRangeValido("bytes 99-199/1000", 100L, 1000L))
        assertFalse(v.contentRangeValido("bytes 100-1000/1000", 100L, 1000L))
        assertFalse(v.contentRangeValido("bytes 100-199/999", 100L, 1000L))
        assertFalse(v.contentRangeValido(null, 100L, 1000L))
        assertFalse(v.contentRangeValido("100-199/1000", 100L, 1000L))
    }

    @Test
    fun backoffExponencialConTope() {
        val v = VerificacionActualizacion
        assertEquals(0L, v.esperaBackoffMs(0))
        assertEquals(5 * 60 * 1000L, v.esperaBackoffMs(1))
        assertEquals(10 * 60 * 1000L, v.esperaBackoffMs(2))
        assertEquals(6 * 60 * 60 * 1000L, v.esperaBackoffMs(50))
    }

    @Test
    fun apkCacheadaExigeRehashCoincidente() {
        val v = VerificacionActualizacion
        assertTrue(v.apkCacheadaValida(true, true, 10L, 10L, sha, sha.uppercase()))
        assertFalse(v.apkCacheadaValida(true, false, 10L, 10L, sha, sha))
        assertFalse(v.apkCacheadaValida(false, true, 10L, 10L, sha, sha))
        assertFalse(v.apkCacheadaValida(true, true, 9L, 10L, sha, sha))
        assertFalse(v.apkCacheadaValida(true, true, 10L, 10L, null, sha))
        assertFalse(v.apkCacheadaValida(true, true, 10L, 10L, "b".repeat(64), sha))
    }

    @Test
    fun marcaApkSinRehash() {
        val v = VerificacionActualizacion
        assertTrue(v.marcaApkSinRehash("$sha|10|20", 10L, 20L, sha.uppercase()))
        assertFalse(v.marcaApkSinRehash(sha, 10L, 20L, sha))
        assertFalse(v.marcaApkSinRehash("$sha|10|21", 10L, 20L, sha))
        assertFalse(v.marcaApkSinRehash(null, 10L, 20L, sha))
    }

    @Test
    fun manifiestoLoopbackSinFirmaSoloEnLoopback() {
        val v = VerificacionActualizacion
        val apkLocal = "http://127.0.0.1:8765/app.apk"
        assertTrue(v.validarManifiesto(1, apkLocal, 10L, sha, null, true) != null)
        assertNull(v.validarManifiesto(1, apkLocal, 10L, sha, null, false))
        assertNull(v.validarManifiesto(0, apkLocal, 10L, sha, sha, true))
        assertNull(v.validarManifiesto(1, "https://evil.example/a.apk", 10L, sha, sha, false))
        assertNull(v.validarManifiesto(1, apkLocal, 0L, sha, sha, true))
    }

    @Test
    fun avisoSemanalDomingoYDiariaExacta() {
        fun cal(anio: Int, mes: Int, dia: Int, hora: Int = 9): Calendar =
            Calendar.getInstance(TimeZone.getTimeZone("Atlantic/Canary")).apply {
                set(anio, mes - 1, dia, hora, 0, 0)
                set(Calendar.MILLISECOND, 0)
            }
        // 2026-12-29 martes; ISO 7 = domingo -> 2027-01-03.
        assertEquals(
            cal(2027, 1, 3).timeInMillis,
            Avisos.siguienteMillis("semanal", 7, 9, 0, cal(2026, 12, 29, 10)),
        )
        // Diaria a la hora exacta ya pasada por igualdad: mañana.
        assertEquals(
            cal(2026, 12, 30).timeInMillis,
            Avisos.siguienteMillis("diaria", 1, 9, 0, cal(2026, 12, 29, 9)),
        )
        // Mensual día 30 en febrero bisiesto: 29.
        assertEquals(
            cal(2028, 2, 29).timeInMillis,
            Avisos.siguienteMillis("mensual", 30, 9, 0, cal(2028, 2, 1)),
        )
    }
}
