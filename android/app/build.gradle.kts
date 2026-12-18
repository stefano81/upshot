plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.github.stefano81.upshot"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.github.stefano81.upshot"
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

    // Release signing: the upload keystore from the environment
    // (CI secrets — see docs/RELEASE.md), falling back to the debug
    // key when the variables are absent so local `flutter run
    // --release` keeps working. All four variables must be set
    // together.
    val ksFile = System.getenv("UPSHOT_KEYSTORE_FILE")
    val ksStorePassword = System.getenv("UPSHOT_KEYSTORE_PASSWORD")
    val ksAlias = System.getenv("UPSHOT_KEY_ALIAS")
    val ksKeyPassword = System.getenv("UPSHOT_KEY_PASSWORD")
    if (ksFile != null &&
        (ksStorePassword == null || ksAlias == null || ksKeyPassword == null)
    ) {
        throw GradleException(
            "UPSHOT_KEYSTORE_FILE is set but the other signing variables are not. " +
                "Set all four (docs/RELEASE.md) or none to use debug signing.",
        )
    }
    signingConfigs {
        if (ksFile != null) {
            create("release") {
                storeFile = file(ksFile)
                storePassword = ksStorePassword
                keyAlias = ksAlias
                keyPassword = ksKeyPassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (ksFile != null) {
                signingConfigs.getByName("release")
            } else {
                // Signing with the debug keys, so `flutter run
                // --release` works without the upload keystore.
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
