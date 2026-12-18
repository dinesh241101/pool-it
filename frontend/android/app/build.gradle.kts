import java.util.Base64

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    // Reads android/app/google-services.json so Firebase SDKs can access config values.
    id("com.google.gms.google-services")
}

// Flutter passes --dart-define values to Gradle as a comma-separated list of
// base64-encoded "KEY=VALUE" pairs under the `dart-defines` project property.
// Reading them here lets the Maps API key stay out of source control while
// still being supplied by the same --dart-define used by the Dart code.
val dartDefines: Map<String, String> = (project.findProperty("dart-defines") as String?)
    ?.split(',')
    ?.mapNotNull { encoded ->
        runCatching {
            val decoded = String(Base64.getDecoder().decode(encoded), Charsets.UTF_8)
            val separator = decoded.indexOf('=')
            if (separator > 0) decoded.substring(0, separator) to decoded.substring(separator + 1) else null
        }.getOrNull()
    }
    ?.toMap()
    ?: emptyMap()

val googleMapsApiKey: String = dartDefines["GOOGLE_MAPS_API_KEY"]
    ?: System.getenv("GOOGLE_MAPS_API_KEY")
    ?: ""

android {
    namespace = "com.example.ridemate.ridemate"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.ridemate.ridemate"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        manifestPlaceholders["googleMapsApiKey"] = googleMapsApiKey
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}
