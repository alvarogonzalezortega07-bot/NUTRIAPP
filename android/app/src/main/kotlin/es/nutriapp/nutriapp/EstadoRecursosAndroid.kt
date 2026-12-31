package es.nutriapp.nutriapp

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager

/** Lectura ligera de batería y RAM disponible; sin datos personales. */
object EstadoRecursosAndroid {
    fun leer(context: Context): Map<String, Any?> {
        val am = context.getSystemService(ActivityManager::class.java)
        val mem = ActivityManager.MemoryInfo()
        am.getMemoryInfo(mem)
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val nivel = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
        val escala = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, 100) ?: 100
        // RA3-IA-16: batería desconocida se declara (-1), no se inventa
        // un 100 % optimista; Dart pausa de forma recuperable.
        val pct = if (nivel >= 0 && escala > 0) (nivel * 100) / escala else -1
        val estado = battery?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
        val cargando = estado == BatteryManager.BATTERY_STATUS_CHARGING ||
            estado == BatteryManager.BATTERY_STATUS_FULL
        return mapOf(
            "bateria" to pct,
            "cargando" to cargando,
            "ramDisponibleMb" to (mem.availMem / (1024 * 1024)).toInt(),
            "ramBaja" to mem.lowMemory,
        )
    }
}
