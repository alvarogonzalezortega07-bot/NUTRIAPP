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
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Actualización automática de NUTRIAPP con el PackageInstaller de Android.
 * - La primera vez (app instalada a mano: su instalador es el navegador o el
 *   gestor de archivos) Android pide confirmar una vez.
 * - Desde entonces NUTRIAPP es su propia instaladora y, con el permiso
 *   UPDATE_PACKAGES_WITHOUT_USER_ACTION, Android 12+ actualiza sin preguntar.
 * Android verifica siempre que la firma coincide antes de reemplazar la app,
 * y conserva todos sus datos.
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
                        "instalador" -> result.success(instaladorActual())
                        "estado" -> result.success(ReceptorInstalacion.leerEstado(this))
                        "instalar" -> {
                            instalar(call.argument<String>("ruta")!!)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    ReceptorInstalacion.guardarEstado(this, "Error al instalar: ${e.message}")
                    result.error("ACTUALIZADOR", e.message, null)
                }
            }
    }

    override fun onResume() {
        super.onResume()
        // Confirmación que Android pidió con la app en segundo plano: se
        // muestra ahora que está en primer plano.
        val pendiente = ReceptorInstalacion.confirmacionPendiente
        if (pendiente != null) {
            ReceptorInstalacion.confirmacionPendiente = null
            try {
                startActivity(pendiente)
            } catch (e: Exception) {
            }
        }
    }

    private fun instaladorActual(): String? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            packageManager.getInstallSourceInfo(packageName).installingPackageName
        } else {
            null
        }

    private fun esSuPropiaInstaladora(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && instaladorActual() == packageName

    private fun instalar(ruta: String) {
        val archivo = File(ruta)
        val instalador = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(packageName)
        params.setSize(archivo.length())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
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
            ReceptorInstalacion.guardarEstado(this, "Instalando ${archivo.name}…")
            sesion.commit(pendiente.intentSender)
        }
    }
}

/** Resultado de cada instalación (se guarda para el diagnóstico de Ajustes). */
class ReceptorInstalacion : BroadcastReceiver() {
    companion object {
        @Volatile
        var confirmacionPendiente: Intent? = null

        private fun archivo(c: Context) = File(c.filesDir, "actualizacion_estado.txt")

        fun guardarEstado(c: Context, texto: String) {
            try {
                val hora = SimpleDateFormat("dd/MM HH:mm", Locale.getDefault()).format(Date())
                archivo(c).writeText("$hora · $texto")
            } catch (e: Exception) {
            }
        }

        fun leerEstado(c: Context): String? =
            try {
                archivo(c).takeIf { it.exists() }?.readText()
            } catch (e: Exception) {
                null
            }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val estado = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val mensaje = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
        when (estado) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirmar: Intent? = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_INTENT)
                }
                guardarEstado(context, "Android pide confirmar la actualización")
                if (confirmar != null) {
                    confirmar.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    confirmacionPendiente = confirmar
                    try {
                        context.startActivity(confirmar)
                        confirmacionPendiente = null
                    } catch (e: Exception) {
                        // Con la app en segundo plano Android puede bloquearlo:
                        // se mostrará al volver a la app (MainActivity.onResume).
                    }
                }
            }
            PackageInstaller.STATUS_SUCCESS -> guardarEstado(context, "Actualización instalada")
            else -> guardarEstado(context, "Instalación fallida ($estado): $mensaje")
        }
    }
}
