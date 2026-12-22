plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.rafiq.platform"
    compileSdk = flutter.compileSdkVersion
    // Preinstalled on GitHub's Ubuntu runner, and newer than Flutter's r28 minimum.
    ndkVersion = "29.0.14206865"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.rafiq.platform"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = maxOf(flutter.minSdkVersion, 23)
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // One architecture. `flutter build apk --target-platform` narrows what
        // Flutter itself compiles, but plugin libraries still arrive for every
        // ABI unless Gradle is told, which is why the build stayed universal.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // One app: the teacher and student app.
    flavorDimensions += "app"
    productFlavors {
        create("user") {
            dimension = "app"
            applicationId = "com.rafiq.platform"
        }
    }

    signingConfigs {
        // Release signing: one fixed keystore so every release installs over the
        // previous one. CI decodes it from secrets into android/app/rafiq-release.jks
        // and passes the passwords through the environment.
        create("release") {
            val ks = file("rafiq-release.jks")
            if (ks.exists()) {
                storeFile = ks
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS") ?: "rafiq"
                keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
            }
        }
        getByName("debug") {
            storeFile = file("debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    // The native libraries ship compressed inside the APK. Stored uncompressed
    // they must be page-aligned in the file, and a build that gets that
    // alignment wrong is refused by the installer with "package appears to be
    // invalid". Compressed libraries have no alignment rule at all, and the
    // file is smaller, which matters on a phone download.
    packaging {
        jniLibs {
            useLegacyPackaging = true
            // One architecture. `ndk { abiFilters }` above narrows what this
            // module compiles, but the libraries that arrive from plugins are
            // still packaged for every ABI, which is why the file stayed
            // universal at 21 MB. These two lines are what actually remove
            // them.
            excludes += listOf("lib/armeabi-v7a/**", "lib/x86_64/**")
        }
    }

    buildTypes {
        release {
            signingConfig = if (file("rafiq-release.jks").exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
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
