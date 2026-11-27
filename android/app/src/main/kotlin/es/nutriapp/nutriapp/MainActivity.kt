package es.nutriapp.nutriapp

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Actualización automática de NUTRIAPP con el PackageInstaller de Android.
 * Desde la segunda actualización la app es su propia instaladora y Android 12+
 * permite actualizar sin preguntar (USER_ACTION_NOT_REQUIRED). Android siempre
 * verifica que la firma coincide antes de reemplazar la app.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/actualizador")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "permisoConcedido" ->
                            result.success(packageManager.canRequestPackageInstalls())
                        "pedirPermiso" -> {
                            startActivity(
                                Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                            result.success(null)
                        }
                        "silenciosa" -> result.success(esSuPropiaInstaladora())
                        "instalar" -> {
                            instalar(call.argument<String>("ruta")!!)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("ACTUALIZADOR", e.message, null)
                }
            }
    }

    private fun esSuPropiaInstaladora(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return false
        val info = packageManager.getInstallSourceInfo(packageName)
        val propia = info.installingPackageName == packageName
        val duena = Build.VERSION.SDK_INT >= 34 && info.updateOwnerPackageName == packageName
        return propia || duena
    }

    private fun instalar(ruta: String) {
        val archivo = File(ruta)
        val instalador = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(packageName)
        params.setSize(archivo.length())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        if (Build.VERSION.SDK_INT >= 34) {
            params.setRequestUpdateOwnership(true)
        }
        val id = instalador.createSession(params)
        instalador.openSession(id).use { sesion ->
            archivo.inputStream().use { entrada ->
                sesion.openWrite("nutriapp.apk", 0, archivo.length()).use { salida ->
                    entrada.copyTo(salida)
                    sesion.fsync(salida)
                }
            }
            val intent = Intent(this, ReceptorInstalacion::class.java)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
            val pendiente = PendingIntent.getBroadcast(this, id, intent, flags)
            sesion.commit(pendiente.intentSender)
        }
    }
}

/** Recibe el resultado; si Android pide confirmar (primera vez), la muestra. */
class ReceptorInstalacion : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val estado = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        if (estado == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            val confirmar: Intent? = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
            } else {
                @Suppress("DEPRECATION")
                intent.getParcelableExtra(Intent.EXTRA_INTENT)
            }
            confirmar?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (confirmar != null) context.startActivity(confirmar)
        }
    }
}
