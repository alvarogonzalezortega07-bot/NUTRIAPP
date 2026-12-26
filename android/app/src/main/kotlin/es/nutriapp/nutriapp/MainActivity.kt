package es.nutriapp.nutriapp

import android.Manifest
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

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

    private val fondo = Executors.newSingleThreadExecutor()
    // IA-19: la espera del mutex (hasta 120 s) no bloquea térmica/recursos.
    private val fondoMutex = Executors.newSingleThreadExecutor()
    private val principal = Handler(Looper.getMainLooper())

    private fun enFondo(
        result: MethodChannel.Result,
        executor: java.util.concurrent.ExecutorService = fondo,
        trabajo: () -> Any?,
    ) {
        val r = ResultadoCanal(result)
        executor.execute {
            try {
                val valor = trabajo()
                principal.post { r.success(valor) }
            } catch (e: Exception) {
                principal.post { r.error("NATIVO", e.message, null) }
            } catch (e: OutOfMemoryError) {
                principal.post { r.error("MEMORIA", e.message, null) }
            }
        }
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
                    "estadoTermico" -> enFondo(result) { EstadoTermicoAndroid.leer(this) }
                    "estadoRecursos" -> enFondo(result) { EstadoRecursosAndroid.leer(this) }
                    "adquirirInferencia" -> {
                        val espera = (call.argument<Number>("timeoutMs") ?: 120_000).toLong()
                        val propietario = call.argument<String>("propietario") ?: ""
                        // tryAcquire puede esperar: nunca en el hilo de UI.
                        enFondo(result, fondoMutex) { MutexInferenciaGemma.adquirir(espera, propietario) }
                    }
                    "liberarInferencia" -> {
                        val r = ResultadoCanal(result)
                        try {
                            MutexInferenciaGemma.liberar(call.argument<String>("propietario") ?: "")
                            r.success(null)
                        } catch (e: Exception) {
                            r.error("MUTEX", e.message, null)
                        }
                    }
                    "estadoInferencia" -> {
                        val r = ResultadoCanal(result)
                        r.success(MutexInferenciaGemma.estado())
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/actualizador")
            .setMethodCallHandler { call, result ->
                val r = ResultadoCanal(result)
                try {
                    when (call.method) {
                        "comprobar" -> {
                            Actualizador.comprobarYa(this)
                            r.success(null)
                        }
                        "diagnostico" -> r.success(Actualizador.diagnostico(this))
                        "permiso" -> r.success(Actualizador.permisoConcedido(this))
                        "pedirPermiso" -> {
                            Actualizador.abrirAjustePermiso(this)
                            r.success(null)
                        }
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("ACTUALIZADOR", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/sistema")
            .setMethodCallHandler { call, result ->
                val r = ResultadoCanal(result)
                try {
                    when (call.method) {
                        "estado" -> r.success(Sistema.estado(this))
                        "pedirInstalar" -> { Actualizador.abrirAjustePermiso(this); r.success(null) }
                        "pedirBateria" -> { Sistema.pedirBateria(this); r.success(null) }
                        "inicioAutomatico" -> { Sistema.abrirInicioAutomatico(this); r.success(null) }
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("SISTEMA", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/modelo")
            .setMethodCallHandler { call, result ->
                val r = ResultadoCanal(result)
                try {
                    when (call.method) {
                        "iniciar" -> {
                            val url = call.argument<String>("url")
                            val destino = call.argument<String>("destino")
                            val tamano = call.argument<Number>("tamano")
                            val sha = call.argument<String>("sha256")
                            if (url.isNullOrBlank() || destino.isNullOrBlank() || tamano == null || sha.isNullOrBlank()) {
                                r.error("MODELO", "Faltan url, destino, tamaño o SHA-256.", null)
                            } else {
                                DescargaModelo.iniciar(this, url, destino, tamano.toLong(), sha)
                                r.success(null)
                            }
                        }
                        "pausar" -> {
                            DescargaModelo.pausar(this)
                            r.success(null)
                        }
                        "reanudar" -> {
                            DescargaModelo.reanudarUsuario(this)
                            r.success(null)
                        }
                        "estado" -> r.success(DescargaModelo.estado(this))
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("MODELO", e.message, null)
                }
            }
    }

    /** Respuesta pendiente de la petición del permiso de notificaciones. */
    private var permisoAvisos: MethodChannel.Result? = null

    private fun canalesNuevos(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/avisos")
            .setMethodCallHandler { call, result ->
                val r = ResultadoCanal(result)
                try {
                    when (call.method) {
                        "permiso" -> r.success(Avisos.permiso(this))
                        "pedirPermiso" -> {
                            if (Avisos.permiso(this)) {
                                r.success(true)
                            } else if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED &&
                                (permisoAvisos == null)
                            ) {
                                permisoAvisos = r
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4712)
                            } else {
                                // Desactivadas en Ajustes de Android: se abre su pantalla.
                                Avisos.abrirAjustesNotificaciones(this)
                                r.success(false)
                            }
                        }
                        "programar" -> {
                            val lista = call.argument<String>("lista") ?: "[]"
                            Avisos.programar(this, lista)
                            r.success(Avisos.programados(this))
                        }
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("AVISOS", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/salud")
            .setMethodCallHandler { call, result ->
                val r = ResultadoCanal(result)
                try {
                    when (call.method) {
                        "estado" -> Salud.estado(this, r)
                        "pedirPermisos" -> Salud.pedirPermisos(this, r)
                        "leer" -> {
                            val desde = call.argument<Number>("desde")?.toLong() ?: 0L
                            Salud.leer(this, desde, r)
                        }
                        "instalar" -> { Salud.instalar(this); r.success(null) }
                        "abrirAjustes" -> { Salud.abrirAjustes(this); r.success(null) }
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("SALUD", e.message, null)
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
            try {
                r?.success(Avisos.permiso(this))
            } catch (_: Exception) {
            }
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

    override fun onDestroy() {
        fondo.shutdownNow()
        fondoMutex.shutdownNow()
        super.onDestroy()
    }
}
