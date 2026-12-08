import java.net.URI
import java.util.Base64
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseRequested = gradle.startParameter.taskNames.any { it.contains("Release", ignoreCase = true) }
val uploadFile = rootProject.file("key.properties")
val uploadProperties = Properties()
if (uploadFile.isFile) uploadFile.inputStream().use { uploadProperties.load(it) }
val uploadKeyPath = uploadProperties.getProperty("storeFile")

if (releaseRequested) {
    val defines = providers.gradleProperty("dart-defines").orNull.orEmpty()
        .split(',').filter { it.isNotEmpty() }
        .map { String(Base64.getDecoder().decode(it), Charsets.UTF_8) }
        .associate { it.substringBefore('=') to it.substringAfter('=', "") }
    for (key in listOf("SHOWROOM_PRIVACY_URL", "SHOWROOM_DELETION_URL")) {
        val uri = runCatching { URI(defines[key].orEmpty()) }.getOrNull()
        val host = uri?.host?.lowercase().orEmpty()
        require(uri?.scheme == "https" && host.contains('.') &&
            host !in setOf("example.com", "example.net", "example.org") &&
            listOf(".test", ".invalid", ".example", ".example.com", ".example.net", ".example.org")
                .none { host.endsWith(it) }) {
            "Configure the public $key HTTPS page with --dart-define before building a release."
        }
    }
    require(uploadKeyPath != null && file(uploadKeyPath).isFile &&
        listOf("storePassword", "keyAlias", "keyPassword").all { !uploadProperties.getProperty(it).isNullOrBlank() }) {
        "Configure the owner's Android upload key in the ignored android/key.properties file."
    }
}

android {
    namespace = "com.showroompulse.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.showroompulse.mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = maxOf(36, flutter.targetSdkVersion)
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (uploadKeyPath != null) create("upload") {
            storeFile = file(uploadKeyPath)
            storePassword = uploadProperties.getProperty("storePassword")
            keyAlias = uploadProperties.getProperty("keyAlias")
            keyPassword = uploadProperties.getProperty("keyPassword")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("upload")
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
