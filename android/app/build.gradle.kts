import groovy.json.JsonSlurper
import java.util.Properties
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

val idFixa = "com.fixa.fixa"
val configuracionFirebase = file("google-services.json")
val firebase = if (configuracionFirebase.isFile) {
    val datos = JsonSlurper().parse(configuracionFirebase) as Map<*, *>
    val proyecto = datos["project_info"] as Map<*, *>
    val clientes = datos["client"] as List<*>
    val cliente = clientes.map { it as Map<*, *> }.firstOrNull {
        val info = it["client_info"] as Map<*, *>
        val android = info["android_client_info"] as Map<*, *>
        android["package_name"] == idFixa
    } ?: error("google-services.json debe incluir la app Android $idFixa.")
    val cuenta = cliente["client_info"] as Map<*, *>
    val clave = (cliente["api_key"] as List<*>).first() as Map<*, *>
    mapOf(
        "google_app_id" to cuenta["mobilesdk_app_id"],
        "google_api_key" to clave["current_key"],
        "gcm_defaultSenderId" to proyecto["project_number"],
        "project_id" to proyecto["project_id"]
    ).mapValues { (nombre, valor) ->
        (valor as? String)?.takeIf { it.isNotBlank() }
            ?: error("Falta $nombre en google-services.json.")
    }
} else {
    emptyMap()
}
// Firma del APK publicado: android/key.properties (no se sube a git). Sin ese archivo, como en
// CI, se usa la firma de depuración y el APK sirve solo para probar.
val firma = Properties().apply {
    val archivo = rootProject.file("key.properties")
    if (archivo.isFile) archivo.inputStream().use { load(it) }
}
android {
    namespace = idFixa

    buildFeatures {
        resValues = firebase.isNotEmpty()
    }

    sourceSets.getByName("main") {
        val extraKotlin = if (firebase.isEmpty()) "src/sinFcm/kotlin" else "src/fcm/kotlin"
        java.srcDir(extraKotlin)
        kotlin.srcDir(extraKotlin)
    }
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = idFixa
        manifestPlaceholders["servicioFcmHabilitado"] = firebase.isNotEmpty()
        firebase.forEach { (nombre, valor) -> resValue("string", nombre, valor) }
        // Android 7.0+: cubre casi todos los celulares en uso.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (!firma.isEmpty) {
            create("release") {
                storeFile = file(firma.getProperty("storeFile"))
                storePassword = firma.getProperty("storePassword")
                keyAlias = firma.getProperty("keyAlias")
                keyPassword = firma.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (firma.isEmpty) "debug" else "release")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    if (firebase.isNotEmpty()) {
        implementation("com.google.firebase:firebase-messaging:25.0.1")
    }
}
