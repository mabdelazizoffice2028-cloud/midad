import java.util.Properties
import java.io.FileInputStream
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keyPropsFile = rootProject.file("key.properties")

android {
    namespace = "com.mustafa.midad"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.mustafa.midad"
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // Review item 2-1: ship exactly the ABIs the Flutter engine is
        // built for (32-bit ARM and 64-bit ARM, see build-apk.yml).
        // Without this, plugin libraries for other ABIs made the APK
        // installable on devices where it then crashed on launch.
        ndk {
            abiFilters += listOf("armeabi-v7a", "arm64-v8a")
        }
    }

    signingConfigs {
        create("release") {
            if (keyPropsFile.exists()) {
                val props = Properties(); props.load(FileInputStream(keyPropsFile))
                storeFile = rootProject.file(props["storeFile"] as String); storePassword = props["storePassword"] as String
                keyAlias = props["keyAlias"] as String; keyPassword = props["keyPassword"] as String
            }
        }
    }
    buildTypes {
        release {
            // Never fall back to the debug key: a release build without
            // key.properties fails below instead of producing an APK
            // signed with the wrong identity.
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

// Fail any release packaging task when the release signing key is not
// configured, with a clear message. Debug builds are unaffected.
gradle.taskGraph.whenReady {
    val releaseTask = allTasks.any { task ->
        val name = task.name.lowercase()
        name.contains("release") &&
            (name.startsWith("assemble") || name.startsWith("bundle") ||
                name.startsWith("package") || name.startsWith("sign"))
    }
    if (releaseTask && !keyPropsFile.exists()) {
        throw GradleException(
            "android/key.properties is missing: refusing to build a release " +
                "signed with the debug key. Restore the Midad release " +
                "keystore and key.properties first."
        )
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
