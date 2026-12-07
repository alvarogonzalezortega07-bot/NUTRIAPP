package es.nutriapp.nutriapp

import android.content.Context
import android.os.Build
import android.os.PowerManager

/** Consulta ligera de la API térmica; Dart limita el sondeo a una vez cada 10 s. */
object EstadoTermicoAndroid {
    fun leer(context: Context): Map<String, Any?> {
        val pm = context.getSystemService(PowerManager::class.java)
        val estado = if (Build.VERSION.SDK_INT >= 29) pm.currentThermalStatus else 0
        val headroom = if (Build.VERSION.SDK_INT >= 30) {
            try {
                pm.getThermalHeadroom(10).takeIf { !it.isNaN() && !it.isInfinite() }?.toDouble()
            } catch (_: RuntimeException) {
                null
            }
        } else {
            null
        }
        return mapOf("estado" to estado, "headroom" to headroom)
    }
}
