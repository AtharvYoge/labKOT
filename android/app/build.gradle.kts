plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.restaurant_pos"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    flavorDimensions += "app"
    productFlavors {
        create("waiter") {
            dimension = "app"
            applicationId = "com.labkot.waiter"
            resValue("string", "app_name", "LabKOT Waiter")
            manifestPlaceholders["appIcon"] = "@drawable/ic_launcher_waiter"
        }
        create("billing") {
            dimension = "app"
            applicationId = "com.labkot.billing"
            resValue("string", "app_name", "LabKOT Billing")
            manifestPlaceholders["appIcon"] = "@drawable/ic_launcher_billing"
        }
        create("kitchen") {
            dimension = "app"
            applicationId = "com.labkot.kitchen"
            resValue("string", "app_name", "LabKOT Kitchen")
            manifestPlaceholders["appIcon"] = "@drawable/ic_launcher_kitchen"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "com.example.restaurant_pos"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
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
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
