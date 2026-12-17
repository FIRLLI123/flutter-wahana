import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Baca otomatis versi, buildNumber, dan env dari 1 file: lib/config/app_version.dart
val appVersionFile = rootProject.file("../lib/config/app_version.dart")
val appVersionContent = if (appVersionFile.exists()) appVersionFile.readText() else ""
val parsedVersionName = Regex("""version\s*=\s*'([^']+)'""").find(appVersionContent)?.groupValues?.get(1)
    ?: (flutter.versionName ?: "1.0.0")
val parsedVersionCode = Regex("""buildNumber\s*=\s*(\d+)""").find(appVersionContent)?.groupValues?.get(1)?.toIntOrNull()
    ?: flutter.versionCode
val parsedAppEnv = Regex("""env\s*=\s*'([^']*)'""").find(appVersionContent)?.groupValues?.get(1)?.trim()
    ?: "staging"

// Baca konfigurasi signing key release dari android/key.properties (jika ada)
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseSigning = keystorePropertiesFile.exists()
if (hasReleaseSigning) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}

android {
    namespace = "com.example.demo_erp4"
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
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.demo_erp4"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = parsedVersionCode
        versionName = parsedVersionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseSigning) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

flutter {
    source = "../.."
}

// Otomatis salin hasil APK ke nama rapi: velo-force-<env>-v<version>.apk
afterEvaluate {
    val envPart = if (parsedAppEnv.isNotEmpty()) "-$parsedAppEnv" else ""
    val flutterApkDir = rootProject.file("../build/app/outputs/flutter-apk")

    tasks.findByName("assembleRelease")?.doLast {
        val srcApk = file("${layout.buildDirectory.get().asFile}/outputs/apk/release/app-release.apk")
        val targetName = "velo-force${envPart}-v${parsedVersionName}.apk"
        if (srcApk.exists()) {
            flutterApkDir.mkdirs()
            val dstApk = File(flutterApkDir, targetName)
            srcApk.copyTo(dstApk, overwrite = true)
            println("✓ APK Velo Force siap: ${dstApk.absolutePath}")
        }
    }

    tasks.findByName("assembleDebug")?.doLast {
        val srcApk = file("${layout.buildDirectory.get().asFile}/outputs/apk/debug/app-debug.apk")
        val targetName = "velo-force${envPart}-v${parsedVersionName}-debug.apk"
        if (srcApk.exists()) {
            flutterApkDir.mkdirs()
            val dstApk = File(flutterApkDir, targetName)
            srcApk.copyTo(dstApk, overwrite = true)
            println("✓ APK Velo Force (Debug) siap: ${dstApk.absolutePath}")
        }
    }
}
