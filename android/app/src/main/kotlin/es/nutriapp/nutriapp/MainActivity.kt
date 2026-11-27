package es.nutriapp.nutriapp

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Puente con la actualización nativa (Actualizador.kt). La app no muestra
 * avisos: comprueba al abrirse y al volver, instala al salir, y un trabajo
 * de Android repite la comprobación cada 30 min aunque la app esté cerrada.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/actualizador")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "comprobar" -> {
                            Actualizador.comprobarYa(this)
                            result.success(null)
                        }
                        "diagnostico" -> result.success(Actualizador.diagnostico(this))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("ACTUALIZADOR", e.message, null)
                }
            }
    }

    override fun onResume() {
        super.onResume()
        Actualizador.enPrimerPlano = true
        Actualizador.programar(this)
        // Confirmación que Android pidió con la app en segundo plano.
        val pendiente = ReceptorInstalacion.confirmacionPendiente
        if (pendiente != null) {
            ReceptorInstalacion.confirmacionPendiente = null
            try {
                startActivity(pendiente)
            } catch (e: Exception) {
            }
        }
        Actualizador.comprobarYa(this)
    }

    override fun onPause() {
        super.onPause()
        Actualizador.enPrimerPlano = false
        Actualizador.alSalir(this)
    }
}
