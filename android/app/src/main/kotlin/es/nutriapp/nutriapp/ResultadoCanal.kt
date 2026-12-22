package es.nutriapp.nutriapp

import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Envuelve [MethodChannel.Result] para que un éxito o error tardío nunca
 * provoque «Reply already submitted» si el motor ya respondió o la Activity
 * se destruyó.
 */
class ResultadoCanal(private val inner: MethodChannel.Result) : MethodChannel.Result {
    private val enviado = AtomicBoolean(false)

    override fun success(result: Any?) {
        if (enviado.compareAndSet(false, true)) {
            try {
                inner.success(result)
            } catch (_: Exception) {
            }
        }
    }

    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
        if (enviado.compareAndSet(false, true)) {
            try {
                inner.error(errorCode, errorMessage, errorDetails)
            } catch (_: Exception) {
            }
        }
    }

    override fun notImplemented() {
        if (enviado.compareAndSet(false, true)) {
            try {
                inner.notImplemented()
            } catch (_: Exception) {
            }
        }
    }
}
