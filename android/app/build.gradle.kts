import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// CI writes android/key.properties from GitHub Secrets. Locally it is usually
// absent, and release builds fall back to the debug key so `flutter run --release` works.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasReleaseKey = keystorePropertiesFile.exists()
if (hasReleaseKey) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "dev.ecibu.driver_scorecard"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    // Store native libraries compressed in the APK. The Android default
    // (uncompressed, so they can be loaded in place) more than doubles the
    // download: one universal APK carries the Flutter engine, the app and
    // SQLCipher for three CPU types. Android unpacks them once at install.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "dev.ecibu.driver_scorecard"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

// When x86_64 is not being built (the all-phones APK is ARM only: every
// Android phone is 64-bit or 32-bit ARM), plugins still bring their own
// x86_64 libraries. On their own they would make an x86_64 device pick that
// folder and fail to start without the Flutter engine, so they are left out.
// A build that targets x86_64 (its own APK, or debug for emulators) keeps
// them.
val flutterTargets = (project.findProperty("target-platform") as String?) ?: ""
if (flutterTargets.isNotEmpty() && !flutterTargets.contains("android-x64")) {
    androidComponents {
        onVariants(selector().withBuildType("release")) { variant ->
            variant.packaging.jniLibs.excludes.addAll(
                listOf("lib/x86_64/**", "lib/x86/**"),
            )
        }
    }
}

// Sentry's native (C/C++) crash module adds ~0.6 MB of native code. The app
// has no C code of its own, so it is left out: Dart and Java/Kotlin crashes
// are still reported. Sentry supports running without it.
configurations.configureEach {
    exclude(group = "io.sentry", module = "sentry-android-ndk")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
