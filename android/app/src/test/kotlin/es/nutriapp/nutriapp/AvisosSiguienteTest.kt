package es.nutriapp.nutriapp

import java.util.Calendar
import java.util.TimeZone
import org.junit.Assert.assertEquals
import org.junit.Test

/** QA2-04/RA-49: próximo aviso, con día 31 en meses cortos. */
class AvisosSiguienteTest {
    private fun cal(anio: Int, mes: Int, dia: Int, hora: Int = 9): Calendar =
        Calendar.getInstance(TimeZone.getTimeZone("Atlantic/Canary")).apply {
            set(anio, mes - 1, dia, hora, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }

    @Test
    fun mensualDia31EnFebreroEsUltimoDia() {
        val r = Avisos.siguienteMillis("mensual", 31, 9, 0, cal(2027, 2, 1))
        val c = cal(2027, 2, 28)
        assertEquals(c.timeInMillis, r)
    }

    @Test
    fun mensualDia31TrasFebreroSaltaAMarzo31() {
        val r = Avisos.siguienteMillis("mensual", 31, 9, 0, cal(2027, 2, 28, 10))
        assertEquals(cal(2027, 3, 31).timeInMillis, r)
    }

    @Test
    fun diariaPasadaLaHoraEsManana() {
        val r = Avisos.siguienteMillis("diaria", 1, 9, 0, cal(2026, 12, 29, 10))
        assertEquals(cal(2026, 12, 30).timeInMillis, r)
    }

    @Test
    fun semanalLunesDesdeMartes() {
        // 2026-12-29 es martes; dia ISO 1 = lunes.
        val r = Avisos.siguienteMillis("semanal", 1, 9, 0, cal(2026, 12, 29, 10))
        assertEquals(cal(2027, 1, 4).timeInMillis, r)
    }
}
