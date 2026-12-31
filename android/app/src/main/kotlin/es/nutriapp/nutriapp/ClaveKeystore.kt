package es.nutriapp.nutriapp

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * RA3-SEG-29: almacén de la clave de datos en Android Keystore propio
 * (AES-256-GCM). El texto cifrado y el IV viven en preferencias
 * privadas; la clave de cifrado nunca sale del Keystore. Alias por
 * nombre (hash) para aislar cuentas. La migración desde el almacén
 * heredado la orquesta Dart con verificación antes de borrar nada.
 */
object ClaveKeystore {
    private const val PREFS = "clave_keystore_v2"

    private fun alias(nombre: String): String {
        val huella = MessageDigest.getInstance("SHA-256")
            .digest(nombre.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
        return "nutriapp_clave_$huella"
    }

    private fun clave(nombre: String, crear: Boolean): SecretKey? {
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (ks.getEntry(alias(nombre), null) as? KeyStore.SecretKeyEntry)
            ?.secretKey?.let { return it }
        if (!crear) return null
        val generador = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore",
        )
        generador.init(
            KeyGenParameterSpec.Builder(
                alias(nombre),
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generador.generateKey()
    }

    fun leer(c: Context, nombre: String): String? {
        val guardado = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(nombre, null) ?: return null
        val partes = guardado.split(".", limit = 2)
        if (partes.size != 2) throw IllegalStateException("valor keystore ilegible")
        val iv = Base64.decode(partes[0], Base64.NO_WRAP)
        val cifrado = Base64.decode(partes[1], Base64.NO_WRAP)
        val clave = clave(nombre, crear = false)
            ?: throw IllegalStateException("clave keystore ausente")
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, clave, GCMParameterSpec(128, iv))
        return String(cipher.doFinal(cifrado), Charsets.UTF_8)
    }

    fun escribir(c: Context, nombre: String, valor: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, clave(nombre, crear = true))
        val cifrado = cipher.doFinal(valor.toByteArray(Charsets.UTF_8))
        val guardado = Base64.encodeToString(cipher.iv, Base64.NO_WRAP) +
            "." + Base64.encodeToString(cifrado, Base64.NO_WRAP)
        val ok = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putString(nombre, guardado).commit()
        if (!ok) throw IllegalStateException("no se pudo guardar en keystore")
    }

    fun borrar(c: Context, nombre: String) {
        c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().remove(nombre).commit()
        val ks = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (ks.containsAlias(alias(nombre))) ks.deleteEntry(alias(nombre))
    }
}
