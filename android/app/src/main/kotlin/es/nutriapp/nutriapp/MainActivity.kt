package es.nutriapp.nutriapp

import android.Manifest
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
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
    // SEG-18: el extra E2E solo se honra en el arranque explícito de
    // laboratorio (sin acción ni datos, como `adb am start -n ... --ez`).
    // Un lanzamiento normal (MAIN/LAUNCHER) con el extra inyectado se
    // ignora. Impacto residual acotado: solo omite actualización y
    // reanudación del modelo en esa sesión; no abre datos ni acceso.
    private fun esE2EModelo(): Boolean {
        val i = intent ?: return false
        return i.action == null && i.data == null &&
            i.getBooleanExtra(EXTRA_E2E_MODELO, false)
    }

    companion object {
        const val EXTRA_E2E_MODELO = "nutriapp.e2e.modelo"
    }

    /** RA3-SEG-05: relanzamiento de confirmación huérfana, una vez. */
    private var huerfanaRelanzada = false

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

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        // RA3-SEG-24: FLAG_SECURE antes de que Flutter pinte nada, si
        // la preferencia nativa (sincronizada desde Ajustes) está
        // activa. Antes se aplicaba desde Dart tras cargar los ajustes
        // cifrados y la miniatura de recientes podía filtrar datos.
        if (getSharedPreferences("privacidad", MODE_PRIVATE)
                .getBoolean("flag_secure", false)
        ) {
            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onCreate(savedInstanceState)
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
        // SEG-14: privacidad visual opcional (FLAG_SECURE: sin capturas
        // ni miniatura en recientes). Lo activa el usuario en Ajustes.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/privacidad")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "flagSecure" -> {
                        val activar = call.argument<Boolean>("activar") ?: false
                        // RA3-SEG-24: espejo nativo no sensible para
                        // aplicarlo en onCreate del próximo arranque.
                        getSharedPreferences("privacidad", MODE_PRIVATE)
                            .edit().putBoolean("flag_secure", activar).apply()
                        if (activar) {
                            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(activar)
                    }
                    else -> result.notImplemented()
                }
            }
        // RA3-SEG-29: clave de datos en Android Keystore propio
        // (AES-256-GCM, alias por nombre). Sustituye al almacén
        // heredado con migración verificada desde Dart; el valor en
        // claro nunca se guarda fuera del Keystore.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutriapp/clave_keystore")
            .setMethodCallHandler { call, result ->
                val r = ResultadoCanal(result)
                try {
                    val nombre = call.argument<String>("nombre")
                        ?: throw IllegalArgumentException("sin nombre")
                    when (call.method) {
                        "leer" -> r.success(ClaveKeystore.leer(this, nombre))
                        "escribir" -> {
                            val valor = call.argument<String>("valor")
                                ?: throw IllegalArgumentException("sin valor")
                            ClaveKeystore.escribir(this, nombre, valor)
                            r.success(null)
                        }
                        "borrar" -> {
                            ClaveKeystore.borrar(this, nombre)
                            r.success(null)
                        }
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("CLAVE_KEYSTORE", e.message, null)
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
                        "estadoActualizacion" -> r.success(Actualizador.estadoActualizacion(this))
                        "instalarAhora" -> {
                            Actualizador.instalarAhora(this)
                            r.success(null)
                        }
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
        // RA-25: volver a primer plano cancela la instalación diferida.
        principal.removeCallbacks(instalarAlSalir)
        if (esE2EModelo()) return // SEG-20: sin trazas en release
        Actualizador.enPrimerPlano = true
        Actualizador.programar(this)
        // La descarga de Gemma (si falta) arranca nada más abrir la app.
        DescargaModelo.reanudar(this)
        // Confirmación que Android pidió con la app en segundo plano.
        val pendiente = ReceptorInstalacion.confirmacionPendiente
        if (pendiente != null) {
            // ACT-01: se muestra la confirmación ya creada y NO se
            // relanza la comprobación en este resume: hacerlo recreaba
            // la sesión y dejaba muerto el botón «Actualizar».
            try {
                startActivity(pendiente)
                ReceptorInstalacion.confirmacionPendiente = null
                return
            } catch (e: Exception) {
                ReceptorInstalacion.confirmacionPendiente = null
            }
        }
        // RA3-SEG-05: confirmación perdida al morir el proceso: se
        // relanza forzada una vez por proceso en vez de dejar el botón
        // muerto hasta caducar la sesión huérfana.
        if (!huerfanaRelanzada && Actualizador.sesionHuerfana(this)) {
            huerfanaRelanzada = true
            Actualizador.instalarAhora(this)
            return
        }
        Actualizador.comprobarYa(this)
        Actualizador.pedirPermisoAlArrancar(this)
    }

    // RA-25: instalar solo tras segundo plano SOSTENIDO. onPause se
    // dispara también al abrir el selector de documentos, la pantalla
    // de permisos de Health Connect o un diálogo del sistema: instalar
    // ahí mataba el proceso con el flujo en curso. Al parar se programa
    // a 90 s y onResume lo cancela; si la actividad termina de verdad
    // (isFinishing) se instala sin esperar.
    private val instalarAlSalir = Runnable {
        if (!esE2EModelo()) Actualizador.alSalir(this)
    }

    override fun onPause() {
        super.onPause()
        if (esE2EModelo()) return
        Actualizador.enPrimerPlano = false
    }

    override fun onStop() {
        super.onStop()
        if (esE2EModelo()) return
        if (isFinishing) {
            Actualizador.alSalir(this)
        } else {
            principal.removeCallbacks(instalarAlSalir)
            principal.postDelayed(instalarAlSalir, 90_000)
        }
    }

    override fun onDestroy() {
        fondo.shutdownNow()
        fondoMutex.shutdownNow()
        super.onDestroy()
    }
}
