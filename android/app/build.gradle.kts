import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// 업로드 서명 키 (Play 업로드용). android/key.properties는 git에 올라가지 않는다.
// 파일이 없으면(다른 컴퓨터 등) 예전처럼 테스트 키로 서명한다. AAB는 업로드 키가 없으면 만들지 않는다(아래 안전장치).
val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}
val hasUploadKey = keystoreProperties.getProperty("storeFile") != null

android {
    namespace = "com.heekangsong.gyeongjosa"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.heekangsong.gyeongjosa"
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
        if (hasUploadKey) {
            create("upload") {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (hasUploadKey) "upload" else "debug")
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

// 안전장치: 테스트 도구가 켜진 채로 Play 업로드용 파일(AAB)이 만들어지지 않게 막는다.
gradle.taskGraph.whenReady {
    if (allTasks.any { it.name == "bundleRelease" }) {
        val config = rootProject.file("../lib/services/app_config.dart").readText()
        if (!hasUploadKey) {
            throw GradleException(
                "업로드 서명 키가 없어요: android/key.properties를 확인하세요. (테스트 키로 서명한 AAB는 Play가 받지 않아요)"
            )
        }
        if (config.contains("testBuild = true")) {
            throw GradleException(
                "출시 전 확인: lib/services/app_config.dart의 testBuild를 false로 바꾼 뒤 다시 빌드하세요."
            )
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
