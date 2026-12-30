package es.nutriapp.nutriapp

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Notificaciones locales de NUTRIAPP (recordatorios de comidas, seguimiento
 * y nuevo plan del mes). Flutter calcula la lista y la entrega aquí; cada
 * aviso se programa con AlarmManager (inexacto, sin permiso de alarmas
 * exactas), se muestra con el canal «avisos» y se reprograma al dispararse y
 * tras reiniciar el móvil o actualizar la app.
 */
object Avisos {
    private const val PREFS = "nutriapp_avisos"
    private const val CLAVE = "lista"
    const val CANAL = "avisos"
    const val EXTRA_ID = "id"

    fun permiso(ctx: Context): Boolean {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        val concedido = Build.VERSION.SDK_INT < 33 ||
            ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        return concedido && nm.areNotificationsEnabled()
    }

    fun abrirAjustesNotificaciones(ctx: Context) {
        val i = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, ctx.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        ctx.startActivity(i)
    }

    private fun crearCanal(ctx: Context) {
        val nm = ctx.getSystemService(NotificationManager::class.java)
        if (nm.getNotificationChannel(CANAL) == null) {
            val c = NotificationChannel(CANAL, "Recordatorios de NUTRIAPP", NotificationManager.IMPORTANCE_DEFAULT)
            c.description = "Comidas, seguimiento del progreso y nuevo plan del mes"
            nm.createNotificationChannel(c)
        }
    }

    /** Guarda la lista (JSON) y programa todos los avisos. */
    fun programar(ctx: Context, json: String) {
        val anterior = leer(ctx)
        // RA-49: un aviso guardado corrupto no tumba la reprogramación.
        for (i in 0 until anterior.length()) {
            try {
                cancelar(ctx, anterior.getJSONObject(i).getInt("id"))
            } catch (_: Exception) {
            }
        }
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(CLAVE, json).apply()
        reprogramarTodo(ctx)
    }

    fun leer(ctx: Context): JSONArray = try {
        JSONArray(ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(CLAVE, "[]"))
    } catch (e: Exception) {
        JSONArray()
    }

    fun programados(ctx: Context): Int = leer(ctx).length()

    fun reprogramarTodo(ctx: Context) {
        crearCanal(ctx)
        val l = leer(ctx)
        for (i in 0 until l.length()) {
            try {
                programarUno(ctx, l.optJSONObject(i) ?: continue)
            } catch (_: Exception) {
                // RA-49: se salta el aviso corrupto; el resto sigue.
            }
        }
    }

    private fun pendiente(ctx: Context, id: Int): PendingIntent {
        val i = Intent(ctx, ReceptorAviso::class.java).putExtra(EXTRA_ID, id)
        return PendingIntent.getBroadcast(
            ctx, 7000 + id, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun cancelar(ctx: Context, id: Int) {
        ctx.getSystemService(AlarmManager::class.java).cancel(pendiente(ctx, id))
    }

    /** Próximo instante (ms) del aviso según su repetición. */
    fun siguiente(a: JSONObject, desde: Calendar): Long = siguienteMillis(
        repeticion = a.getString("repeticion"),
        dia = a.optInt("dia", 1),
        hora = a.getInt("hora"),
        minuto = a.getInt("minuto"),
        desde = desde,
    )

    /** QA2-04: lógica pura testeable en JVM sin Android ni JSON. */
    fun siguienteMillis(
        repeticion: String,
        dia: Int,
        hora: Int,
        minuto: Int,
        desde: Calendar,
    ): Long {
        val c = desde.clone() as Calendar
        c.set(Calendar.HOUR_OF_DAY, hora)
        c.set(Calendar.MINUTE, minuto)
        c.set(Calendar.SECOND, 0)
        c.set(Calendar.MILLISECOND, 0)
        when (repeticion) {
            "semanal" -> {
                // 1 = lunes … 7 = domingo (ISO), como en Dart.
                val objetivo = dia % 7 + 1 // Calendar: 1 = domingo
                while (c.get(Calendar.DAY_OF_WEEK) != objetivo || !c.after(desde)) c.add(Calendar.DAY_OF_MONTH, 1)
            }
            "mensual" -> {
                // RA-49: día 31 en mes corto = último día del mes, sin
                // saltar al mes siguiente por leniencia de Calendar.
                fun fijarDia() {
                    val ultimo = c.getActualMaximum(Calendar.DAY_OF_MONTH)
                    c.set(Calendar.DAY_OF_MONTH, minOf(dia, ultimo))
                }
                fijarDia()
                if (!c.after(desde)) {
                    c.set(Calendar.DAY_OF_MONTH, 1)
                    c.add(Calendar.MONTH, 1)
                    fijarDia()
                }
            }
            else -> if (!c.after(desde)) c.add(Calendar.DAY_OF_MONTH, 1)
        }
        return c.timeInMillis
    }

    private fun programarUno(ctx: Context, a: JSONObject) {
        val am = ctx.getSystemService(AlarmManager::class.java)
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, siguiente(a, Calendar.getInstance()), pendiente(ctx, a.getInt("id")))
    }

    fun disparar(ctx: Context, id: Int) {
        val l = leer(ctx)
        var aviso: JSONObject? = null
        for (i in 0 until l.length()) {
            val candidato = l.optJSONObject(i) ?: continue
            if (candidato.optInt("id", -1) == id) aviso = candidato
        }
        val a = aviso ?: return
        crearCanal(ctx)
        if (permiso(ctx)) {
            val abrir = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
                ?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val pi = PendingIntent.getActivity(ctx, 9000 + id, abrir, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            // SEG-13: en pantalla bloqueada solo se ve el aviso genérico;
            // el texto completo exige desbloquear (VISIBILITY_PRIVATE).
            val publica = android.app.Notification.Builder(ctx, CANAL)
                .setSmallIcon(R.drawable.ic_aviso)
                .setContentTitle("NUTRIAPP")
                .setContentText("Tienes un recordatorio")
                .build()
            val n = android.app.Notification.Builder(ctx, CANAL)
                .setSmallIcon(R.drawable.ic_aviso)
                .setContentTitle(a.getString("titulo"))
                .setContentText(a.getString("texto"))
                .setStyle(android.app.Notification.BigTextStyle().bigText(a.getString("texto")))
                .setVisibility(android.app.Notification.VISIBILITY_PRIVATE)
                .setPublicVersion(publica)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .build()
            ctx.getSystemService(NotificationManager::class.java).notify(id, n)
        }
        programarUno(ctx, a)
    }
}

class ReceptorAviso : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // SEG-18: receptor no exportado; aun así se valida la acción y el id.
        if (intent.action != null) return
        val id = intent.getIntExtra(Avisos.EXTRA_ID, -1)
        if (id < 0) return
        Avisos.disparar(context, id)
    }
}

/** Reprograma los avisos tras reiniciar el móvil o actualizar la app. */
class ReceptorArranqueAvisos : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // SEG-18: solo acciones del sistema declaradas en el manifiesto.
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) return
        Avisos.reprogramarTodo(context)
    }
}
