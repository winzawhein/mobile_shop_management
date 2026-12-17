plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The registered Android app is the signed release package.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
    tasks.matching { it.name == "processDebugGoogleServices" }.configureEach {
        enabled = false
    }
}

android {
    namespace = "com.phoneyone.shop"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.phoneyone.shop"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val signingPath = System.getenv("FAST_FIX_KEYSTORE")
    if (!signingPath.isNullOrBlank()) {
        signingConfigs.create("fastFix") {
            storeFile = file(signingPath)
            storePassword = System.getenv("FAST_FIX_KEY_PASSWORD")
            keyPassword = storePassword
            keyAlias = "phone-shop"
        }
    }
    buildTypes {
        debug { applicationIdSuffix = ".debug" }
        release {
            if (!signingPath.isNullOrBlank()) signingConfig = signingConfigs.getByName("fastFix")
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
dependencies { implementation("androidx.print:print:1.0.0") }
