
plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseStore = providers.environmentVariable("BLUMARK_KEYSTORE_PATH").orNull
val releaseStorePassword = providers.environmentVariable("BLUMARK_KEYSTORE_PASSWORD").orNull
val releaseKeyAlias = providers.environmentVariable("BLUMARK_KEY_ALIAS").orNull
val releaseKeyPassword = providers.environmentVariable("BLUMARK_KEY_PASSWORD").orNull
val hasReleaseSigning = listOf(releaseStore, releaseStorePassword, releaseKeyAlias, releaseKeyPassword)
    .all { !it.isNullOrBlank() }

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
            create("blumarkRelease") {
                storeFile = file(requireNotNull(releaseStore))
                storePassword = releaseStorePassword
                keyAlias = releaseKeyAlias
                keyPassword = releaseKeyPassword
            }
        }
    }

    buildTypes {
        debug { manifestPlaceholders["blumarkAllowCleartext"] = "true" }
        release {
            if (hasReleaseSigning) signingConfig = signingConfigs.getByName("blumarkRelease")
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


gradle.taskGraph.whenReady {
    if (allTasks.any { it.project == project && (it.name.startsWith("package") || it.name.startsWith("bundle")) && it.name.contains("Release") } && !hasReleaseSigning) {
        throw GradleException("BluMark release signing requires BLUMARK_KEYSTORE_PATH, BLUMARK_KEYSTORE_PASSWORD, BLUMARK_KEY_ALIAS and BLUMARK_KEY_PASSWORD.")
    }
}
