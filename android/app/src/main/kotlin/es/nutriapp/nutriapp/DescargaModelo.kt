package es.nutriapp.nutriapp

import android.app.DownloadManager
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Descarga del modelo Gemma con el gestor de descargas de Android
 * (DownloadManager): sigue aunque la app se cierre, HyperOS la mande a
 * segundo plano o el móvil se reinicie, reanuda sola tras cortes de red y no
 * muestra notificaciones. Al terminar verifica la huella SHA-256 publicada
 * en el catálogo y deja la marca «.ok» que la parte Flutter comprueba.
 * El archivo se guarda en la carpeta privada de la app (Android/data), que
 * Android conserva al actualizar la app.
 */
object DescargaModelo {
    private const val PREFS = "descarga_modelo"
    private const val ID_VERIFICAR = 7201
    private val verificando = AtomicBoolean(false)

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun dm(c: Context) = c.getSystemService(DownloadManager::class.java)

    fun carpeta(c: Context): File =
        File(c.getExternalFilesDir(null) ?: c.filesDir, "modelos").apply { mkdirs() }

    private fun destino(c: Context, nombre: String) = File(carpeta(c), nombre)
    private fun parte(c: Context, nombre: String) = File(carpeta(c), "$nombre.parte")
    private fun marca(c: Context, nombre: String) = File(carpeta(c), "$nombre.ok")

    private fun listo(c: Context, nombre: String, tamano: Long, sha: String): Boolean {
        val d = destino(c, nombre)
        val m = marca(c, nombre)
        return d.exists() && d.length() == tamano && m.exists() && m.readText().trim() == sha
    }

    /** Inicia (o continúa) la descarga. Idempotente. */
    fun iniciar(c: Context, url: String, nombre: String, tamano: Long, sha: String) {
        prefs(c).edit()
            .putString("url", url).putString("nombre", nombre)
            .putLong("tamano", tamano).putString("sha", sha)
            .apply()
        asegurar(c)
    }

    /** Tras reiniciar o actualizar la app: continúa con lo guardado. */
    fun reanudar(c: Context) {
        if (prefs(c).getString("nombre", null) != null) asegurar(c)
    }

    private fun asegurar(c: Context) {
        val p = prefs(c)
        val url = p.getString("url", null) ?: return
        val nombre = p.getString("nombre", null) ?: return
        val tamano = p.getLong("tamano", 0)
        val sha = p.getString("sha", null) ?: return
        if (listo(c, nombre, tamano, sha)) return
        val id = p.getLong("id", -1)
        if (id >= 0) {
            when (estadoDm(c, id)?.first) {
                DownloadManager.STATUS_RUNNING,
                DownloadManager.STATUS_PENDING,
                DownloadManager.STATUS_PAUSED -> return
                DownloadManager.STATUS_SUCCESSFUL -> {
                    programarVerificacion(c)
                    return
                }
                else -> {
                    try {
                        dm(c).remove(id)
                    } catch (e: Exception) {
                    }
                }
            }
        }
        // Reintentos espaciados si Android dio la descarga por fallida.
        val ahora = System.currentTimeMillis()
        if (id >= 0 && ahora - p.getLong("ultimo_intento", 0) < 60_000L) return
        p.edit().putLong("ultimo_intento", ahora).apply()
        // Nueva descarga (DownloadManager no reutiliza archivos ajenos).
        parte(c, nombre).delete()
        val r = DownloadManager.Request(Uri.parse(url))
            .setDestinationUri(Uri.fromFile(parte(c, nombre)))
            .setNotificationVisibility(DownloadManager.Request.VISIBILITY_HIDDEN)
            .setAllowedOverMetered(true)
            .setAllowedOverRoaming(true)
            .setTitle("Gemma 4 · NUTRIAPP")
            .addRequestHeader("User-Agent", "NUTRIAPP")
        p.edit().putLong("id", dm(c).enqueue(r)).putString("error", null).apply()
    }

    /** (estado, descargados, total) según DownloadManager. */
    private fun estadoDm(c: Context, id: Long): Triple<Int, Long, Long>? = try {
        dm(c).query(DownloadManager.Query().setFilterById(id)).use { cur ->
            if (!cur.moveToFirst()) null else Triple(
                cur.getInt(cur.getColumnIndexOrThrow(DownloadManager.COLUMN_STATUS)),
                cur.getLong(cur.getColumnIndexOrThrow(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)),
                cur.getLong(cur.getColumnIndexOrThrow(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)),
            )
        }
    } catch (e: Exception) {
        null
    }

    /** Estado para la parte Flutter: listo, porcentaje y ruta del archivo. */
    fun estado(c: Context): Map<String, Any?> {
        val p = prefs(c)
        val nombre = p.getString("nombre", null)
            ?: return mapOf("listo" to false, "porcentaje" to 0)
        val tamano = p.getLong("tamano", 0)
        val sha = p.getString("sha", "") ?: ""
        if (listo(c, nombre, tamano, sha)) {
            return mapOf("listo" to true, "porcentaje" to 100, "ruta" to destino(c, nombre).path)
        }
        val e = estadoDm(c, p.getLong("id", -1))
        if (e == null) asegurar(c) // la descarga se perdió: se vuelve a pedir
        if (e?.first == DownloadManager.STATUS_SUCCESSFUL) programarVerificacion(c)
        if (e?.first == DownloadManager.STATUS_FAILED) asegurar(c)
        val hechos = e?.second ?: 0
        val pct = if (tamano > 0) (hechos * 100 / tamano).toInt().coerceIn(0, 99) else 0
        return mapOf(
            "listo" to false,
            "porcentaje" to pct,
            "verificando" to verificando.get(),
            "error" to p.getString("error", null),
        )
    }

    fun programarVerificacion(c: Context) {
        val js = c.getSystemService(JobScheduler::class.java) ?: return
        js.schedule(
            JobInfo.Builder(ID_VERIFICAR, ComponentName(c, TrabajoVerificarModelo::class.java))
                .setOverrideDeadline(0)
                .build()
        )
    }

    /** Verifica la huella SHA-256 y deja el modelo listo. */
    fun verificar(c: Context) {
        if (!verificando.compareAndSet(false, true)) return
        try {
            val p = prefs(c)
            val nombre = p.getString("nombre", null) ?: return
            val tamano = p.getLong("tamano", 0)
            val sha = p.getString("sha", null) ?: return
            if (listo(c, nombre, tamano, sha)) return
            val f = parte(c, nombre)
            if (!f.exists() || f.length() != tamano) return
            val md = MessageDigest.getInstance("SHA-256")
            f.inputStream().use { e ->
                val buf = ByteArray(4 shl 20)
                while (true) {
                    val n = e.read(buf)
                    if (n < 0) break
                    md.update(buf, 0, n)
                }
            }
            val hex = md.digest().joinToString("") { "%02x".format(it) }
            if (hex == sha) {
                val d = destino(c, nombre)
                d.delete()
                if (!f.renameTo(d)) throw IllegalStateException("no se pudo mover el modelo")
                marca(c, nombre).writeText(sha)
                // Borra modelos anteriores (otra versión o variante).
                carpeta(c).listFiles()?.forEach {
                    if (!it.name.startsWith(nombre)) it.delete()
                }
                p.edit().remove("id").putString("error", null).apply()
            } else {
                f.delete()
                p.edit().remove("id").putString("error", "huella SHA-256 distinta: se descarga de nuevo").apply()
                asegurar(c)
            }
        } catch (e: Exception) {
            prefs(c).edit().putString("error", e.message).apply()
        } finally {
            verificando.set(false)
        }
    }
}

/** Fin de una descarga de Android: si es la del modelo, se verifica. */
class ReceptorDescargaModelo : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        DescargaModelo.programarVerificacion(context)
    }
}

class TrabajoVerificarModelo : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Thread {
            DescargaModelo.verificar(applicationContext)
            jobFinished(params, false)
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean = true
}
