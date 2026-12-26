import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Sin google-services.json (PR, fork, desarrollo) se omite el plugin: la
// app compila y el modo local funciona. CI inyecta el archivo desde el
// secreto GOOGLE_SERVICES_JSON_BASE64 cuando está disponible.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

// Firma fija de NUTRIAPP: CI crea android/key.properties a partir de los
// secretos del repositorio. Sin ellos se usa la firma de depuración.
val propiedadesFirma = Properties()
val archivoFirma = rootProject.file("key.properties")
if (archivoFirma.exists()) {
    propiedadesFirma.load(FileInputStream(archivoFirma))
}

android {
    namespace = "es.nutriapp.nutriapp"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "es.nutriapp.nutriapp"
        // LiteRT-LM (Gemma 4 local) exige Android 11 (API 30) o superior.
        minSdk = maxOf(flutter.minSdkVersion, 30)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Solo la prueba E2E define otro manifiesto de actualizaciones.
        manifestPlaceholders["urlActualizaciones"] = System.getenv("NUTRIAPP_URL_ACTUALIZACIONES") ?: ""
        // Solo las pruebas en emulador desactivan Impeller (su GPU por software se cae con él).
        manifestPlaceholders["impeller"] = System.getenv("NUTRIAPP_IMPELLER") ?: "true"
    }

    signingConfigs {
        if (archivoFirma.exists()) {
            create("release") {
                keyAlias = propiedadesFirma.getProperty("keyAlias")
                keyPassword = propiedadesFirma.getProperty("keyPassword")
                storeFile = file(propiedadesFirma.getProperty("storeFile"))
                storePassword = propiedadesFirma.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (archivoFirma.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // Reglas para ML Kit (solo se usa el alfabeto latino).
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Health Connect (lectura de peso y composición corporal de Fitdays y otras apps).
    implementation("androidx.health.connect:connect-client:1.1.0")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
}

// El lint interno de AGP se bloquea al analizar el Javadoc de algunos
// complementos (p. ej. file_selector_android). «lintVital» solo analiza; no
// cambia el APK. La app no tiene código Java/Kotlin propio que revisar.
rootProject.subprojects {
    tasks.matching { it.name.startsWith("lintVital") }.configureEach {
        enabled = false
    }
}
