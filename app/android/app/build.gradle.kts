import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

// Release signing comes from android/key.properties (gitignored). CI writes
// it with an ephemeral keystore per build; with no file the release build
// falls back to the debug keys, as before.
val keyPropsFile = rootProject.file("key.properties")
val keyProps = Properties()
if (keyPropsFile.exists()) {
    keyPropsFile.inputStream().use { keyProps.load(it) }
}

// A build that goes to Play must be signed with the kept upload key. The
// fallback to the debug keys below exists for `flutter run --release` only, so
// the bundle workflow passes -PrequireUploadKey=true and a missing keystore
// then fails here instead of producing a debug-signed bundle Play rejects
// (docs/play-release.md).
if (project.hasProperty("requireUploadKey") && !keyPropsFile.exists()) {
    throw GradleException(
        "requireUploadKey is set but app/android/key.properties is missing. " +
            "A Play upload must be signed with the upload key, not the debug keys."
    )
}

android {
    namespace = "com.jaylak.mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.jaylak.mobile"
        // Left on the Flutter defaults on purpose, because today they are what
        // Google Play asks for: Flutter 3.50 defaults to compileSdk 36,
        // targetSdk 36 and minSdk 24, and from 31 August 2026 Play requires new
        // apps and updates to target Android 16 (API 36).
        // (developer.android.com/google/play/requirements/target-sdk)
        //
        // minSdk is a different question from targetSdk. Play sets no minimum
        // minSdk at all; the floor here is the stack's: Flutter 3.50 supports
        // Android 24 and later (23 and earlier are unsupported), and the
        // Firebase Android SDK requires API 24. So 24 is as low as this app can
        // go, and pinning a number here would only go stale against the SDK.
        // (docs.flutter.dev/reference/supported-platforms,
        //  firebase.google.com/docs/android/setup)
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
        if (keyPropsFile.exists()) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    lint {
        // The release-build lint pass crashes inside lint itself on the
        // Firebase plugin sources (NoSuchMethodError in its Kotlin parser),
        // which fails every release build. Lint is not a gate here.
        checkReleaseBuilds = false
    }

    buildTypes {
        release {
            // Code and resource shrinking, declared here instead of left to the
            // Flutter plugin's defaults, so the release build type says what it
            // does. The plugin sets both anyway (FlutterPlugin.kt) and feeds in
            // proguard-android-optimize.txt and its own flutter_proguard_rules.pro;
            // proguard-rules.pro is the app's layer on top of those, and holds the
            // only rules this project adds by hand.
            //
            // proguard-android-optimize.txt is the only default file AGP 9 accepts:
            // proguard-android.txt carries -dontoptimize and is rejected outright.
            //
            // Resource shrinking is why res/raw/keep_push_strings.xml exists: the
            // push strings are looked up by name when a push arrives, so nothing in
            // the code refers to them.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )

            // Real release keys are a Play-phase task. Until then: the CI
            // keystore when key.properties exists, else the debug keys so
            // `flutter run --release` keeps working.
            signingConfig = if (keyPropsFile.exists()) {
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
