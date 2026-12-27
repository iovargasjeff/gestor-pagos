plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// El APK de distribución se firma en un trabajo aislado de GitHub Actions.
val distribution = providers.environmentVariable("GESTOR_DISTRIBUTION").orNull == "true"

android {
    namespace = "com.iovargasjeff.gestor_pagos"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        applicationId = if (distribution) "com.iovargasjeff.gestorpagos" else "com.iovargasjeff.gestor_pagos"
        manifestPlaceholders["appLabel"] = if (distribution) "Mis pagos" else "Gestor de pagos"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = if (distribution) null else signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
