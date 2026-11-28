package es.nutriapp.nutriapp

import android.app.Activity
import android.os.Bundle
import android.widget.ScrollView
import android.widget.TextView

class PrivacidadHealthConnect : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        title = "Privacidad · NUTRIAPP"
        val margen = (24 * resources.displayMetrics.density).toInt()
        val contenido = TextView(this).apply {
            setPadding(margen, margen, margen, margen)
            textSize = 17f
            text = "NUTRIAPP consulta el peso de Health Connect solo cuando eliges importar y con tu permiso. " +
                "Puedes revisar las mediciones antes de guardarlas. Las seleccionadas quedan cifradas " +
                "en tu historial local. NUTRIAPP no escribe datos en Health Connect. " +
                "Puedes eliminar una medición importada desde Evolución o retirar el permiso en Health Connect."
        }
        setContentView(ScrollView(this).apply { addView(contenido) })
    }
}
