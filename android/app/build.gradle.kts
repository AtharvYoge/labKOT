import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.labkot.pos"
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
            resValue("string", "app_name", "LabKOT Counter")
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
        // Overridden by product flavors (com.labkot.*).
        applicationId = "com.labkot.restaurant_pos"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // Prefer android/key.properties when present.
            // Copy android/key.properties.example → android/key.properties for store builds.
            // Set -PLABKOT_REQUIRE_RELEASE_KEYSTORE=true (or env) to fail if missing.
            val keystorePropertiesFile = rootProject.file("key.properties")
            val requireKeystore =
                (project.findProperty("LABKOT_REQUIRE_RELEASE_KEYSTORE") as String?)
                    ?.equals("true", ignoreCase = true) == true ||
                    System.getenv("LABKOT_REQUIRE_RELEASE_KEYSTORE") == "true"

            if (keystorePropertiesFile.exists()) {
                val keystoreProperties = Properties()
                keystoreProperties.load(FileInputStream(keystorePropertiesFile))
                signingConfigs.create("release") {
                    keyAlias = keystoreProperties["keyAlias"] as String
                    keyPassword = keystoreProperties["keyPassword"] as String
                    storeFile = file(keystoreProperties["storeFile"] as String)
                    storePassword = keystoreProperties["storePassword"] as String
                }
                signingConfig = signingConfigs.getByName("release")
            } else if (requireKeystore) {
                throw GradleException(
                    "LABKOT_REQUIRE_RELEASE_KEYSTORE=true but android/key.properties is missing. " +
                        "Copy android/key.properties.example and fill store credentials.",
                )
            } else {
                logger.warn(
                    "LabKOT: release signing falls back to debug keys. " +
                        "Do not ship this APK to customers.",
                )
                signingConfig = signingConfigs.getByName("debug")
            }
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
