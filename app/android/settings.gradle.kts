pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

// R8 9.4 ahead of the 9.5 the Android Gradle plugin bundles. From 9.5 on (9.6 included), R8
// keeps the desugared library's Collection interface on the app's collections, though nothing
// calls the method it stands for (Collection.toArray(IntFunction)), and the release would take
// desugar_jdk_libs (GPL) along -- which the check after l8DexDesugarLibRelease refuses
// (docs/development/app.md, "Licenses"). Older than 9.4, R8 lacks what this plugin calls.
// Before moving it on, or the plugin: a release build (flutter build appbundle --release)
// must still pass that check.
buildscript {
    repositories {
        google()
    }
    dependencies {
        classpath("com.android.tools:r8:9.4.38")
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.5.3" apply false
    id("org.jetbrains.kotlin.android") version "2.5.0" apply false
    // The home screen widgets: Glance is Compose, and their client — generated from the
    // contract, as the Dart one is — serializes with kotlinx.serialization.
    id("org.jetbrains.kotlin.plugin.compose") version "2.5.0" apply false
    id("org.jetbrains.kotlin.plugin.serialization") version "2.5.0" apply false
    id("org.openapi.generator") version "7.28.0" apply false
}

include(":app")
