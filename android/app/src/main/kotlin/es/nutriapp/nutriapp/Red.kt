package es.nutriapp.nutriapp

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Estado REAL de la conexión para la interfaz: distingue «sin red», «red sin
 * Internet» (Wi-Fi sin salida o portal cautivo: Android no la ha validado) y
 * «conectada». Tener Wi-Fi no se toma como que Internet responde.
 * La app funciona en local en todos los casos; esto solo informa.
 */
class Red(private val contexto: Context) : EventChannel.StreamHandler {
    private val cm = contexto.getSystemService(ConnectivityManager::class.java)
    private val principal = Handler(Looper.getMainLooper())
    private var callback: ConnectivityManager.NetworkCallback? = null

    fun estadoActual(): String {
        val caps = cm?.getNetworkCapabilities(cm.activeNetwork) ?: return "sin_red"
        return estadoDe(caps)
    }

    private fun estadoDe(caps: NetworkCapabilities): String = when {
        !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) -> "sin_red"
        !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) -> "sin_internet"
        caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) &&
            !caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) &&
            !caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "conectada_movil"
        else -> "conectada"
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(arguments)
        val enviar: (String) -> Unit = { e ->
            principal.post {
                try {
                    events.success(e)
                } catch (_: Exception) {
                }
            }
        }
        enviar(try { estadoActual() } catch (e: Exception) { "desconocida" })
        val cb = object : ConnectivityManager.NetworkCallback() {
            override fun onCapabilitiesChanged(network: Network, caps: NetworkCapabilities) = enviar(estadoDe(caps))
            // RA-49: perder una red no es quedarse sin red si queda otra.
            override fun onLost(network: Network) =
                enviar(try { estadoActual() } catch (e: Exception) { "desconocida" })
            override fun onUnavailable() = enviar("sin_red")
        }
        try {
            cm?.registerDefaultNetworkCallback(cb)
            callback = cb
        } catch (e: Exception) {
            enviar("desconocida")
        }
    }

    override fun onCancel(arguments: Any?) {
        callback?.let { try { cm?.unregisterNetworkCallback(it) } catch (e: Exception) {} }
        callback = null
    }
}
