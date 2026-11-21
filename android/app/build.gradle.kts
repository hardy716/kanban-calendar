import java.util.Properties

// 릴리스 서명 키. 저장소에 올리지 않는다 — `android/key.properties`는
// .gitignore에 있고, 양식은 `android/key.properties.example`에 있다.
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.hardy.kanbanboard"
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
        // 스토어에 올린 뒤에는 **영구적으로 바꿀 수 없다.** 제출 전에
        // Flutter 템플릿 기본값(`com.hardy.template`)에서 바꿨다.
        // macOS 타겟이 이미 쓰던 ID에 맞춰 네 플랫폼을 통일했다.
        applicationId = "com.hardy.kanbanboard"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            // key.properties가 없으면 비워 둔다. 아래 buildTypes가 그 경우를
            // **빌드 실패**로 만든다 — 디버그 키로 조용히 떨어지는 것이
            // 이번에 고친 바로 그 문제다(누구나 아는 키로 서명된 앱이 나간다).
            keystoreProperties.getProperty("storeFile")?.let {
                storeFile = rootProject.file(it)
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            if (keystoreProperties.getProperty("storeFile") == null) {
                // 디버그 키로 대체하지 않는다. Play Store는 거부하고,
                // 사이드로드하면 누구나 위조할 수 있는 키로 서명된다.
                throw GradleException(
                    "릴리스 서명 키가 없다. android/key.properties.example을 보고 " +
                        "android/key.properties를 만들어라. " +
                        "(디버그 키로 릴리스를 서명하지 않는다)"
                )
            }
            signingConfig = signingConfigs.getByName("release")

            // 릴리스에서 코드 축소·난독화를 켠다. 기본값은 꺼짐이라
            // 클래스 이름과 문자열이 그대로 담긴다.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}
