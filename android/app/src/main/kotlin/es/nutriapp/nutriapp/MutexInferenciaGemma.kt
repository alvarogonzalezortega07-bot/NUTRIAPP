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

    fun adquirir(timeoutMs: Long): Boolean {
        val ok = try {
            semaforo.tryAcquire(timeoutMs.coerceAtLeast(1L), TimeUnit.MILLISECONDS)
        } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
            false
        }
        if (ok) {
            val n = enCurso.incrementAndGet()
            maxObservado.updateAndGet { prev -> if (n > prev) n else prev }
        }
        return ok
    }

    fun liberar() {
        val n = enCurso.get()
        if (n > 0) enCurso.decrementAndGet()
        if (semaforo.availablePermits() == 0) semaforo.release()
    }

    fun estado(): Map<String, Any> = mapOf(
        "enCurso" to enCurso.get(),
        "maxConcurrente" to maxObservado.get(),
        "disponible" to (semaforo.availablePermits() > 0),
    )
}
