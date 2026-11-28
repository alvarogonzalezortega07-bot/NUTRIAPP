package es.nutriapp.nutriapp

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings

/**
 * Requisitos del sistema para que NUTRIAPP se actualice sola y prepare Gemma
 * en segundo plano, sobre todo en móviles Xiaomi (HyperOS/MIUI), que cierran
 * los procesos en segundo plano si no se autoriza:
 *  1. Permiso «Instalar apps desconocidas» (obligatorio para actualizarse).
 *  2. Batería «Sin restricciones» (que Android no pare la descarga ni las
 *     comprobaciones de versión).
 *  3. «Inicio automático» de Xiaomi (que el sistema deje despertar a la app
 *     tras una actualización o un reinicio).
 */
object Sistema {
    fun esXiaomi() = Build.MANUFACTURER.lowercase().let { it.contains("xiaomi") || it.contains("redmi") || it.contains("poco") }

    fun bateriaLibre(c: Context): Boolean =
        c.getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(c.packageName)

    fun estado(c: Context): Map<String, Any> = mapOf(
        "permisoInstalar" to c.packageManager.canRequestPackageInstalls(),
        "bateriaLibre" to bateriaLibre(c),
        "esXiaomi" to esXiaomi(),
        "fabricante" to Build.MANUFACTURER,
        "android" to Build.VERSION.SDK_INT,
    )

    fun pedirBateria(c: Context) {
        val intentos = listOf(
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:${c.packageName}")),
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
        )
        abrir(c, intentos)
    }

    fun abrirInicioAutomatico(c: Context) {
        val intentos = listOf(
            Intent().setComponent(ComponentName("com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity")),
            Intent("miui.intent.action.OP_AUTO_START").addCategory(Intent.CATEGORY_DEFAULT),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:${c.packageName}")),
        )
        abrir(c, intentos)
    }

    private fun abrir(c: Context, intentos: List<Intent>) {
        for (i in intentos) {
            try {
                c.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            } catch (e: Exception) {
            }
        }
    }
}
