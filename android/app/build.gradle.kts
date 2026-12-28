import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        getByName("debug") {
            storeFile = file("wared-debug.jks")
            storePassword = "wareddebug"
            keyAlias = "wareddebug"
            keyPassword = "wareddebug"
        }
    }
    namespace = "com.wared.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // flutter_local_notifications بيطلب desugaring (java.time على أندرويد قديم)
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        applicationId = "com.wared.app"
        minSdk = 23
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    lint {
        // lintVital بيكسر بناء الـrelease على إضافة google_sign_in (خطأ في محلل JavaDoc)
        checkReleaseBuilds = false
        abortOnError = false
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    // قراءة الباركود بموديل جوجل الموجود على الجهاز (خدمات جوجل بلاي)
    // بدل ما الموديل يتضمّن جوه التطبيق — التطبيق بيصغر بحوالين ٧ ميجا.
    implementation("com.google.android.gms:play-services-mlkit-barcode-scanning:18.3.1")
}

// استبعاد الموديل المدمج اللي بتجيبعه مكتبة المسح.
configurations.configureEach {
    exclude(group = "com.google.mlkit", module = "barcode-scanning")
}

flutter {
    source = "../.."
}
