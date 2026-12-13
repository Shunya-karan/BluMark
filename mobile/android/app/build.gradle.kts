
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

dependencies {
    implementation("androidx.core:core:1.17.0")
    implementation("com.google.crypto.tink:tink-android:1.13.0")
}

val releaseSigning = listOf(
    "BLUMARK_KEYSTORE", "BLUMARK_STORE_PASSWORD", "BLUMARK_KEY_ALIAS", "BLUMARK_KEY_PASSWORD"
).associateWith { providers.environmentVariable(it).orNull }
val hasReleaseSigning = releaseSigning.values.all { !it.isNullOrBlank() }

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

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = file(releaseSigning.getValue("BLUMARK_KEYSTORE")!!)
                storePassword = releaseSigning.getValue("BLUMARK_STORE_PASSWORD")
                keyAlias = releaseSigning.getValue("BLUMARK_KEY_ALIAS")
                keyPassword = releaseSigning.getValue("BLUMARK_KEY_PASSWORD")
            }
        }
    }

    buildTypes {
        debug { manifestPlaceholders["blumarkAllowCleartext"] = "true" }
        release {
            signingConfig = signingConfigs.findByName("release")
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

// Hook packaging and bundle signing rather than configuration so debug and IDE sync still work.
tasks.configureEach {
    if (name.contains("Release") && (name.startsWith("package") || name.startsWith("sign"))) {
        doFirst {
            check(hasReleaseSigning) { "Configure BLUMARK_KEYSTORE, BLUMARK_STORE_PASSWORD, BLUMARK_KEY_ALIAS and BLUMARK_KEY_PASSWORD for release signing." }
        }
    }
}
