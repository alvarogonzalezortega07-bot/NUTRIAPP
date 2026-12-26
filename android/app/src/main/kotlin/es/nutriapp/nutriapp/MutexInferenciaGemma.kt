package es.nutriapp.nutriapp

import java.util.concurrent.Semaphore
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/**
 * Semáforo nativo: como máximo UNA sesión Gemma (carga o inferencia) a la vez.
 * Dart lo adquiere por MethodChannel antes de cargar o inferir y lo libera
 * al terminar, también si hay error o cancelación.
 */
object MutexInferenciaGemma {
    private val semaforo = Semaphore(1, true)
    private val enCurso = AtomicInteger(0)
    private val maxObservado = AtomicInteger(0)

    // IA-18: propietario actual. Solo quien adquirió puede liberar; una
    // liberación tardía o duplicada no suelta el mutex de otra inferencia.
    @Volatile
    private var propietario: String? = null

    fun adquirir(timeoutMs: Long, propietario: String = ""): Boolean {
        val ok = try {
            semaforo.tryAcquire(timeoutMs.coerceAtLeast(1L), TimeUnit.MILLISECONDS)
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }
        if (ok) {
            this.propietario = propietario.ifEmpty { null }
            val n = enCurso.incrementAndGet()
            maxObservado.updateAndGet { prev -> if (n > prev) n else prev }
        }
        return ok
    }

    /** Libera solo si [propietario] es el dueño (o no hay dueño registrado). */
    fun liberar(propietario: String = ""): Boolean {
        val actual = this.propietario
        // IA-19: liberar exige el token exacto del propietario.
        if (actual != null && actual != propietario) {
            return false
        }
        if (actual == null && propietario.isNotEmpty() && enCurso.get() > 0) {
            return false
        }
        if (enCurso.get() <= 0) return false
        this.propietario = null
        enCurso.decrementAndGet()
        if (semaforo.availablePermits() == 0) semaforo.release()
        return true
    }

    fun estado(): Map<String, Any> = mapOf(
        "enCurso" to enCurso.get(),
        "maxConcurrente" to maxObservado.get(),
        "disponible" to (semaforo.availablePermits() > 0),
    )
}
