import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 출시용 업로드 키 정보 (android/key.properties). 이 파일과 키 파일은 저장소에 올리지 않음 (.gitignore)
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
val hasUploadKey = keystorePropertiesFile.exists()
if (hasUploadKey) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
// GitHub 빌드에서 서명 없는 출시용 AAB 를 만들 때 UNSIGNED_RELEASE=true (서명은 Cat님 컴퓨터나 로컬에서 업로드 키로)
val unsignedRelease = System.getenv("UNSIGNED_RELEASE") == "true"
// 실제 AdMob 앱 ID 는 빌드할 때 -PadmobAppId=... 또는 환경 변수 ADMOB_APP_ID 로. 없으면 구글 테스트 앱 ID
val admobAppId = (project.findProperty("admobAppId") as String?)
    ?: System.getenv("ADMOB_APP_ID")?.takeIf { it.isNotBlank() }
    ?: "ca-app-pub-3940256099942544~3347511713"

android {
    namespace = "com.colorwatersort.color_water_sort"
    // 최신 AdMob·AndroidX 라이브러리가 요구하는 컴파일 SDK
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // 알림 플러그인(flutter_local_notifications)이 예약 알림에 쓰는 최신 자바 기능을 옛 안드로이드에서도 쓰게 함
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.colorwatersort.color_water_sort"
        // AdMob 최소 요구 버전은 23. Flutter 기본값(현재 24)이 더 높으면 그 값을 씀
        minSdk = maxOf(23, flutter.minSdkVersion)
        // Google Play: 2026-08-31부터 새 앱·업데이트는 Android 16(API 36) 이상을 대상으로 해야 함
        targetSdk = maxOf(36, flutter.targetSdkVersion)
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["admobAppId"] = admobAppId
    }

    // 테스트 빌드용 고정 서명 키. 빌드할 때마다 서명이 바뀌면 새 APK 를
    // 기존 앱 위에 설치할 수 없어서(지우고 다시 깔아야 해서) 저장소에 함께 둠.
    // 스토어 출시 땐 본인 upload-keystore 로 교체하고 이 파일은 공개하지 마세요.
    signingConfigs {
        create("test") {
            storeFile = file("test-signing.keystore")
            storePassword = "android"
            keyAlias = "testkey"
            keyPassword = "android"
        }
        if (hasUploadKey) {
            create("upload") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        debug {
            signingConfig = signingConfigs.getByName("test")
        }
        release {
            // 업로드 키가 있으면 그 키로(출시용), UNSIGNED_RELEASE 면 서명 없이, 아니면 테스트 키로(테스트 APK)
            signingConfig = when {
                hasUploadKey -> signingConfigs.getByName("upload")
                unsignedRelease -> null
                else -> signingConfigs.getByName("test")
            }
            // 코드 축소(R8) 때 광고 라이브러리가 쓰는 클래스가 지워져 앱이 꺼지지 않도록 규칙 적용
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
