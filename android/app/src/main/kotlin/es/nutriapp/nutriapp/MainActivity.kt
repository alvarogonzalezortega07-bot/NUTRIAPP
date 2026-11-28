package es.nutriapp.nutriapp

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Puente con la actualización nativa (Actualizador.kt). La app no muestra
 * avisos: comprueba al abrirse y al volver, instala al salir, y un trabajo
 * de Android repite la comprobación cada 30 min aunque la app esté cerrada.
 */
class MainActivity : FlutterFragmentActivity() {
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
                        "permiso" -> result.success(Actualizador.permisoConcedido(this))
                        "pedirPermiso" -> {
                            Actualizador.abrirAjustePermiso(this)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("ACTUALIZADOR", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/sistema")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "estado" -> result.success(Sistema.estado(this))
                        "pedirInstalar" -> { Actualizador.abrirAjustePermiso(this); result.success(null) }
                        "pedirBateria" -> { Sistema.pedirBateria(this); result.success(null) }
                        "inicioAutomatico" -> { Sistema.abrirInicioAutomatico(this); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("SISTEMA", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/recordatorios")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "permiso" -> result.success(Recordatorios.permiso(this))
                        "abrirPermisos" -> {
                            Recordatorios.abrirPermisos(this)
                            result.success(null)
                        }
                        "listar" -> result.success(Recordatorios.listar(this))
                        "guardar" -> {
                            Recordatorios.guardar(
                                this,
                                requireNotNull(call.argument<String>("tipo")),
                                requireNotNull(call.argument<Boolean>("activo")),
                                requireNotNull(call.argument<Int>("hora")),
                                requireNotNull(call.argument<Int>("minuto")),
                            )
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("RECORDATORIOS", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/modelo")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "iniciar" -> {
                            DescargaModelo.iniciar(
                                this,
                                call.argument<String>("url")!!,
                                call.argument<String>("destino")!!,
                                (call.argument<Number>("tamano")!!).toLong(),
                                call.argument<String>("sha256")!!,
                            )
                            result.success(null)
                        }
                        "estado" -> result.success(DescargaModelo.estado(this))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("MODELO", e.message, null)
                }
            }
    }

    override fun onResume() {
        super.onResume()
        Actualizador.enPrimerPlano = true
        Actualizador.programar(this)
        // La descarga de Gemma (si falta) arranca nada más abrir la app.
        DescargaModelo.reanudar(this)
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
        Actualizador.pedirPermisoAlArrancar(this)
    }

    override fun onPause() {
        super.onPause()
        Actualizador.enPrimerPlano = false
        Actualizador.alSalir(this)
    }
}
