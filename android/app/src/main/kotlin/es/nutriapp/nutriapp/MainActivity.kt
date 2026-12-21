package es.nutriapp.nutriapp

import android.Manifest
import android.content.Intent
import android.os.Build
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Puente con la actualización nativa (Actualizador.kt). La app no muestra
 * avisos: comprueba al abrirse y al volver, instala al salir, y un trabajo
 * de Android repite la comprobación cada 30 min aunque la app esté cerrada.
 */
class MainActivity : FlutterActivity() {
    private fun esE2EModelo(): Boolean = intent?.getBooleanExtra(EXTRA_E2E_MODELO, false) == true

    companion object {
        const val EXTRA_E2E_MODELO = "nutriapp.e2e.modelo"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        canalesNuevos(flutterEngine)
        // Estado real de la conexión (sin red / red sin Internet / conectada).
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/red")
            .setStreamHandler(Red(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/rendimiento")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "estadoTermico" -> result.success(EstadoTermicoAndroid.leer(this))
                    "estadoRecursos" -> result.success(EstadoRecursosAndroid.leer(this))
                    else -> result.notImplemented()
                }
            }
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
                        "pausar" -> {
                            DescargaModelo.pausar(this)
                            result.success(null)
                        }
                        "reanudar" -> {
                            DescargaModelo.reanudarUsuario(this)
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

    /** Respuesta pendiente de la petición del permiso de notificaciones. */
    private var permisoAvisos: MethodChannel.Result? = null

    private fun canalesNuevos(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/avisos")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "permiso" -> result.success(Avisos.permiso(this))
                        "pedirPermiso" -> {
                            if (Avisos.permiso(this)) {
                                result.success(true)
                            } else if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED &&
                                (permisoAvisos == null)
                            ) {
                                permisoAvisos = result
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4712)
                            } else {
                                // Desactivadas en Ajustes de Android: se abre su pantalla.
                                Avisos.abrirAjustesNotificaciones(this)
                                result.success(false)
                            }
                        }
                        "programar" -> {
                            Avisos.programar(this, call.argument<String>("lista")!!)
                            result.success(Avisos.programados(this))
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("AVISOS", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/salud")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "estado" -> Salud.estado(this, result)
                        "pedirPermisos" -> Salud.pedirPermisos(this, result)
                        "leer" -> Salud.leer(this, (call.argument<Number>("desde")!!).toLong(), result)
                        "instalar" -> { Salud.instalar(this); result.success(null) }
                        "abrirAjustes" -> { Salud.abrirAjustes(this); result.success(null) }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("SALUD", e.message, null)
                }
            }
    }

    // Health Connect devuelve aquí el resultado de su pantalla de permisos.
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == Salud.PETICION) Salud.resultadoPermisos(data, resultCode)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 4712) {
            val r = permisoAvisos
            permisoAvisos = null
            r?.success(Avisos.permiso(this))
        }
    }

    override fun onResume() {
        super.onResume()
        if (esE2EModelo()) {
            Log.i("NUTRIAPP_E2E", "Arranque de transporte aislado; se omite actualización/permisos")
            return
        }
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
        if (esE2EModelo()) return
        Actualizador.enPrimerPlano = false
        Actualizador.alSalir(this)
    }
}
