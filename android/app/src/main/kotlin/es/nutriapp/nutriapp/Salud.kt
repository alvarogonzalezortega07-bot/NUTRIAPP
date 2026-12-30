package es.nutriapp.nutriapp

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.BodyFatRecord
import androidx.health.connect.client.records.HeightRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.WeightRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.time.Instant
import kotlin.reflect.KClass

/**
 * Integración real con Health Connect (sustituto de Google Fit en Android):
 * solo LECTURA de peso, grasa corporal y altura, que las
 * básculas como Fitdays (Xiaomi) vuelcan en Health Connect. NUTRIAPP no
 * escribe nada en Health Connect.
 */
object Salud {
    private const val PAQUETE_HC = "com.google.android.apps.healthdata"
    const val PETICION = 4711
    private val ambito = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    val permisos: Set<String> = setOf(
        HealthPermission.getReadPermission(WeightRecord::class),
        HealthPermission.getReadPermission(BodyFatRecord::class),
        HealthPermission.getReadPermission(HeightRecord::class),
    )

    /** Respuesta pendiente de la petición de permisos. */
    var pendiente: MethodChannel.Result? = null

    fun disponibilidad(ctx: Context): String =
        when (HealthConnectClient.getSdkStatus(ctx, PAQUETE_HC)) {
            HealthConnectClient.SDK_AVAILABLE -> "disponible"
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "actualizar"
            else -> "no_disponible"
        }

    fun estado(ctx: Context, r: MethodChannel.Result) {
        val d = disponibilidad(ctx)
        if (d != "disponible") {
            r.success(mapOf("disponibilidad" to d, "concedidos" to emptyList<String>(), "total" to permisos.size))
            return
        }
        ambito.launch {
            try {
                val c = HealthConnectClient.getOrCreate(ctx).permissionController.getGrantedPermissions()
                val mios = c.intersect(permisos).toList()
                withContext(Dispatchers.Main) {
                    r.success(mapOf("disponibilidad" to d, "concedidos" to mios, "total" to permisos.size))
                }
            } catch (e: Exception) {
                withContext(Dispatchers.Main) { r.error("SALUD", e.message, null) }
            }
        }
    }

    fun pedirPermisos(a: Activity, r: MethodChannel.Result) {
        if (disponibilidad(a) != "disponible") {
            r.success(emptyList<String>())
            return
        }
        pendiente?.success(emptyList<String>())
        pendiente = r
        val intent = PermissionController.createRequestPermissionResultContract().createIntent(a, permisos)
        a.startActivityForResult(intent, PETICION)
    }

    fun resultadoPermisos(datos: Intent?, codigo: Int) {
        val r = pendiente ?: return
        pendiente = null
        val concedidos = PermissionController.createRequestPermissionResultContract().parseResult(codigo, datos)
        try {
            r.success(concedidos.intersect(permisos).toList())
        } catch (_: Exception) {
        }
    }

    private suspend fun <T : Record> todos(c: HealthConnectClient, tipo: KClass<T>, desde: Instant): List<T> {
        val salida = mutableListOf<T>()
        var token: String? = null
        do {
            val resp = c.readRecords(
                ReadRecordsRequest(tipo, TimeRangeFilter.between(desde, Instant.now()), pageToken = token)
            )
            salida.addAll(resp.records)
            token = resp.pageToken
            // RA-49: cota dura de registros por importación.
        } while (token != null && salida.size < 10_000)
        return salida
    }

    /** Lee las mediciones desde [desdeMs]. Cada una: tipo, instante (ms), valor y app de origen. */
    fun leer(ctx: Context, desdeMs: Long, r: MethodChannel.Result) {
        ambito.launch {
            try {
                val c = HealthConnectClient.getOrCreate(ctx)
                val concedidos = c.permissionController.getGrantedPermissions()
                val desde = Instant.ofEpochMilli(desdeMs)
                val lista = mutableListOf<Map<String, Any>>()
                fun origen(rec: Record) = rec.metadata.dataOrigin.packageName
                if (HealthPermission.getReadPermission(WeightRecord::class) in concedidos) {
                    for (x in todos(c, WeightRecord::class, desde)) lista.add(
                        mapOf("tipo" to "peso", "ms" to x.time.toEpochMilli(), "valor" to x.weight.inKilograms, "origen" to origen(x))
                    )
                }
                if (HealthPermission.getReadPermission(BodyFatRecord::class) in concedidos) {
                    for (x in todos(c, BodyFatRecord::class, desde)) lista.add(
                        mapOf("tipo" to "grasa", "ms" to x.time.toEpochMilli(), "valor" to x.percentage.value, "origen" to origen(x))
                    )
                }
                if (HealthPermission.getReadPermission(HeightRecord::class) in concedidos) {
                    for (x in todos(c, HeightRecord::class, desde)) lista.add(
                        mapOf("tipo" to "altura", "ms" to x.time.toEpochMilli(), "valor" to x.height.inMeters, "origen" to origen(x))
                    )
                }
                withContext(Dispatchers.Main) { r.success(lista) }
            } catch (e: Exception) {
                withContext(Dispatchers.Main) { r.error("SALUD", e.message, null) }
            }
        }
    }

    /** Instalar o actualizar Health Connect (Play Store). */
    fun instalar(ctx: Context) {
        val uri = Uri.parse("market://details?id=$PAQUETE_HC&url=healthconnect%3A%2F%2Fonboarding")
        ctx.startActivity(Intent(Intent.ACTION_VIEW, uri).setPackage("com.android.vending").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    /** Ajustes de Health Connect (para retirar permisos). */
    fun abrirAjustes(ctx: Context) {
        val accion = if (android.os.Build.VERSION.SDK_INT >= 34) "android.health.connect.action.HEALTH_HOME_SETTINGS"
        else HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS
        ctx.startActivity(Intent(accion).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }
}
