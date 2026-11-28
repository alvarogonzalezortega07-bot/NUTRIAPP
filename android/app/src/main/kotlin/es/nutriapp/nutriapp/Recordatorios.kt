package es.nutriapp.nutriapp

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Settings
import java.util.Calendar

internal object Recordatorios {
    private const val CANAL = "nutriapp_recordatorios"
    private const val PREFS = "horarios_recordatorios"
    private const val AVISO = "es.nutriapp.nutriapp.RECORDATORIO"
    private const val TIPO = "tipo"

    private data class Tipo(val id: Int, val mensaje: String, val mensual: Boolean = false)
    private val tipos = mapOf(
        "desayuno" to Tipo(8301, "Es hora del desayuno"),
        "comida" to Tipo(8302, "Es hora de la comida"),
        "cena" to Tipo(8303, "Es hora de la cena"),
        "hidratacion" to Tipo(8304, "Recuerda hidratarte"),
        "seguimiento" to Tipo(8305, "Revisa tu seguimiento nutricional"),
        "dieta" to Tipo(8306, "Ya puedes preparar la dieta de este mes", mensual = true),
        "suplementacion" to Tipo(8307, "Revisa tu plan de suplementación"),
    )

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)

    private fun canal(context: Context) {
        manager(context).createNotificationChannel(
            NotificationChannel(CANAL, "Recordatorios nutricionales", NotificationManager.IMPORTANCE_DEFAULT)
        )
    }

    fun permiso(context: Context): Boolean {
        canal(context)
        val gestor = manager(context)
        return gestor.areNotificationsEnabled() &&
            gestor.getNotificationChannel(CANAL).importance != NotificationManager.IMPORTANCE_NONE
    }

    fun abrirPermisos(context: Context) {
        canal(context)
        context.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
    }

    fun listar(context: Context): Map<String, List<Any>> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return tipos.keys.mapNotNull { tipo ->
            if (!prefs.contains("$tipo.hora")) null
            else tipo to listOf(
                prefs.getBoolean("$tipo.activo", false),
                prefs.getInt("$tipo.hora", 8),
                prefs.getInt("$tipo.minuto", 0),
            )
        }.toMap()
    }

    fun guardar(context: Context, tipo: String, activo: Boolean, hora: Int, minuto: Int) {
        val datos = requireNotNull(tipos[tipo])
        require(hora in 0..23 && minuto in 0..59)
        val antiguo = listar(context)[tipo]
        try {
            aplicarHorario(context, tipo, datos, activo, hora, minuto)
            check(context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("$tipo.activo", activo)
                .putInt("$tipo.hora", hora)
                .putInt("$tipo.minuto", minuto)
                .commit())
        } catch (error: Exception) {
            aplicarHorario(
                context, tipo, datos, antiguo?.get(0) == true,
                antiguo?.get(1) as? Int ?: hora, antiguo?.get(2) as? Int ?: minuto,
            )
            throw error
        }
    }

    fun reprogramar(context: Context) {
        for ((tipo, horario) in listar(context)) {
            val datos = tipos.getValue(tipo)
            aplicarHorario(context, tipo, datos, horario[0] as Boolean, horario[1] as Int, horario[2] as Int)
        }
    }

    private fun aplicarHorario(context: Context, tipo: String, datos: Tipo, activo: Boolean, hora: Int, minuto: Int) {
        val alarma = context.getSystemService(AlarmManager::class.java)
        val aviso = PendingIntent.getBroadcast(
            context, datos.id, Intent(context, ReceptorRecordatorios::class.java)
                .setAction(AVISO).putExtra(TIPO, tipo),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (!activo) {
            alarma.cancel(aviso)
            manager(context).cancel(datos.id)
            return
        }
        val ahora = System.currentTimeMillis()
        val siguiente = Calendar.getInstance().apply {
            if (datos.mensual) set(Calendar.DAY_OF_MONTH, 1)
            set(Calendar.HOUR_OF_DAY, hora)
            set(Calendar.MINUTE, minuto)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= ahora) add(
                if (datos.mensual) Calendar.MONTH else Calendar.DAY_OF_YEAR, 1,
            )
        }
        alarma.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, siguiente.timeInMillis, aviso)
    }

    fun recibir(context: Context, intent: Intent) {
        if (intent.action != AVISO) {
            reprogramar(context)
            return
        }
        val tipo = intent.getStringExtra(TIPO) ?: return
        val horario = listar(context)[tipo] ?: return
        val datos = tipos.getValue(tipo)
        if (horario[0] != true) return
        aplicarHorario(context, tipo, datos, true, horario[1] as Int, horario[2] as Int)
        if (!permiso(context)) return
        val abrir = PendingIntent.getActivity(
            context, 8300, Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val aviso = Notification.Builder(context, CANAL)
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle("NUTRIAPP")
            .setContentText(datos.mensaje)
            .setContentIntent(abrir)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setAutoCancel(true)
            .build()
        manager(context).notify(datos.id, aviso)
    }
}

class ReceptorRecordatorios : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Recordatorios.recibir(context, intent)
}
