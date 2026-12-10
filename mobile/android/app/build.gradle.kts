
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

dependencies {
    implementation("androidx.core:core:1.17.0")
    implementation("com.google.crypto.tink:tink-android:1.13.0")
}

android {
    namespace = "com.blumark.blumark"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        manifestPlaceholders["blumarkAllowCleartext"] = "false"
        applicationId = "com.blumark.blumark"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    flavorDimensions += "role"
    productFlavors {
        create("student") {
            dimension = "role"
            applicationIdSuffix = ".student"
            manifestPlaceholders["appName"] = "BluMark Student"
        }
        create("teacher") {
            dimension = "role"
            applicationIdSuffix = ".teacher"
            manifestPlaceholders["appName"] = "BluMark Teacher"
        }
    }

    buildTypes {
        debug { manifestPlaceholders["blumarkAllowCleartext"] = "true" }
        release {
            // Local release APKs use the Android debug signing key.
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
