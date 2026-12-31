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
    // QA-06: SDK/NDK fijados en el repo (valores de Flutter 3.50.4), no
    // delegados a lo que traiga el Flutter del ejecutor.
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "es.nutriapp.nutriapp"
        // LiteRT-LM (Gemma 4 local) exige Android 11 (API 30) o superior.
        minSdk = 30
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Solo la prueba E2E define otro manifiesto de actualizaciones.
        manifestPlaceholders["urlActualizaciones"] = System.getenv("NUTRIAPP_URL_ACTUALIZACIONES") ?: ""
        manifestPlaceholders["actualizacionesE2e"] =
            if (System.getenv("NUTRIAPP_URL_ACTUALIZACIONES").isNullOrBlank()) "false" else "true"
        // Solo las pruebas en emulador desactivan Impeller (su GPU por software se cae con él).
        manifestPlaceholders["impeller"] = System.getenv("NUTRIAPP_IMPELLER") ?: "true"
        // RA3-QA: cleartext loopback solo si la compilación E2E lo pide
        // explícitamente; producción siempre sin cleartext.
        manifestPlaceholders["redConfig"] =
            if (System.getenv("NUTRIAPP_RED_E2E") == "si") {
                "@xml/network_security_config_e2e"
            } else {
                "@xml/network_security_config"
            }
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

    // RA3-QA: lint de release bloqueante para :app (antes solo
    // lintVital implícito y parcial).
    lint {
        abortOnError = true
        checkReleaseBuilds = true
        warningsAsErrors = false
    }

    buildTypes {
        release {
            signingConfig = if (archivoFirma.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // QA-21: R8 + reducción de recursos para bajar el tamaño de la
            // APK universal (~140 MB en 0.1.366; una sola APK para el
            // actualizador). Las reglas de
            // proguard-rules.pro conservan Firebase/ML Kit/LiteRT-LM y el
            // código propio; CI compila release en cada PR para ejercerlo.
            isMinifyEnabled = true
            isShrinkResources = true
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
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.11.0")
    // QA-14: tests JVM del código Kotlin propio (actualizador).
    testImplementation("junit:junit:4.13.2")
}

// QA-07: lintVital bloqueante para el código propio (:app, ~2.000 líneas
// Kotlin). Solo se desactiva en subproyectos de complementos, donde AGP se
// bloquea al analizar su Javadoc (p. ej. file_selector_android).
rootProject.subprojects {
    if (name != "app") {
        tasks.matching { it.name.startsWith("lintVital") }.configureEach {
            enabled = false
        }
    }
}
