import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.vadn.radicaldex"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.vadn.radicaldex"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // The release key is only configured when key.properties exists, so
        // debug builds work on machines without the keystore.
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    // A release build is always signed with the release key. An APK signed
    // with the debug key cannot be updated by the real release without
    // uninstalling the app, which erases the caught Pokémon.
    val releaseSigning = signingConfigs.findByName("release")

    buildTypes {
        if (providers.gradleProperty("radicalDexProfileReleaseSigning").orNull == "true") {
            getByName("profile").signingConfig = releaseSigning
        }
        release {
            signingConfig = releaseSigning
        }
    }
}

flutter {
    source = "../.."
}

gradle.taskGraph.whenReady {
    val releaseTask = allTasks.any { task ->
        task.project == project &&
            (task.name.startsWith("assemble") || task.name.startsWith("bundle")) &&
            task.name.endsWith("Release")
    }
    if (releaseTask && !keystorePropertiesFile.exists()) {
        throw GradleException(
            "android/key.properties is missing: release builds must be signed " +
                "with the release key.",
        )
    }
}
