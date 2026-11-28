import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.dulmina.moneymanager.money_manager"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        create("release") {
            val isReleaseTask = gradle.startParameter.taskNames.any {
                it.contains("Release", ignoreCase = true)
            }

            if (!keystorePropertiesFile.exists()) {
                if (isReleaseTask) {
                    throw GradleException(
                        "Release signing failed: android/key.properties is missing. " +
                            "Copy android/key.properties.example to android/key.properties and configure your release keystore."
                    )
                }
            } else {
                val keyAliasVal = keystoreProperties.getProperty("keyAlias")?.trim()
                val keyPasswordVal = keystoreProperties.getProperty("keyPassword")?.trim()
                val storeFileVal = keystoreProperties.getProperty("storeFile")?.trim()
                val storePasswordVal = keystoreProperties.getProperty("storePassword")?.trim()

                val missingOrPlaceholder = listOf(
                    "keyAlias" to keyAliasVal,
                    "keyPassword" to keyPasswordVal,
                    "storeFile" to storeFileVal,
                    "storePassword" to storePasswordVal
                ).filter { (_, v) ->
                    v.isNullOrEmpty() || v.startsWith("REPLACE_WITH_") || v.startsWith("your_")
                }.map { (k, _) -> k }

                if (missingOrPlaceholder.isNotEmpty()) {
                    if (isReleaseTask) {
                        throw GradleException(
                            "Release signing failed: android/key.properties has missing or placeholder values for: " +
                                missingOrPlaceholder.joinToString(", ")
                        )
                    }
                } else {
                    val resolvedStoreFile = file(storeFileVal!!)
                    if (!resolvedStoreFile.exists()) {
                        if (isReleaseTask) {
                            throw GradleException(
                                "Release signing failed: keystore file not found at '$storeFileVal'."
                            )
                        }
                    } else {
                        keyAlias = keyAliasVal
                        keyPassword = keyPasswordVal
                        storeFile = resolvedStoreFile
                        storePassword = storePasswordVal
                    }
                }
            }
        }
    }

    defaultConfig {
        applicationId = "com.dulmina.moneymanager.money_manager"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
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
    implementation("androidx.core:core-ktx:1.16.0")
}
