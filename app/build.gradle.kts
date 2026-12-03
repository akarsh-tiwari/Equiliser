import com.android.build.gradle.internal.api.BaseVariantOutputImpl
import java.io.File

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "com.equiliser.dsp"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.equiliser.dsp"
        minSdk = 28
        targetSdk = 35
        versionCode = 6
        versionName = "1.0.0"

        vectorDrawables {
            useSupportLibrary = true
        }
    }

    base {
        archivesName.set("Equiliser-Pro-v${defaultConfig.versionName}")
    }

    signingConfigs {
        create("release") {
            val ksFile = rootProject.file("release-keystore.jks")
            if (ksFile.exists()) {
                storeFile = ksFile
                storePassword = System.getenv("EQUILISER_STORE_PASS") ?: "EquiliserPro2026!"
                keyAlias = System.getenv("EQUILISER_KEY_ALIAS") ?: "equiliser_pro_key"
                keyPassword = System.getenv("EQUILISER_KEY_PASS") ?: "EquiliserPro2026!"
                enableV1Signing = true
                enableV2Signing = true
                enableV3Signing = true
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            isDebuggable = false
            val relSigning = signingConfigs.findByName("release")
            if (relSigning?.storeFile != null) {
                signingConfig = relSigning
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }

    applicationVariants.all {
        val ver = versionName ?: "1.0.0"
        val bt = buildType.name
        outputs.all {
            (this as? BaseVariantOutputImpl)?.outputFileName = "Equiliser-Pro-v${ver}-${bt}.apk"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    packaging {
        resources {
            excludes += "/META-INF/{AL2.0,LGPL2.1}"
        }
    }
}

tasks.matching { it.name == "assembleRelease" }.configureEach {
    doLast {
        val relApk = layout.buildDirectory.file("outputs/apk/release/Equiliser-Pro-v1.0.0-release.apk").get().asFile
        val signedCopy = File(relApk.parentFile, "Equiliser-Pro-v1.0.0-signed.apk")
        if (relApk.exists()) {
            relApk.copyTo(signedCopy, overwrite = true)
        }
    }
}

dependencies {
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.core.splashscreen)
    implementation(libs.androidx.lifecycle.runtime.ktx)
    implementation(libs.androidx.lifecycle.runtime.compose)
    implementation(libs.androidx.lifecycle.viewmodel.compose)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.androidx.compose.bom))
    implementation(libs.androidx.ui)
    implementation(libs.androidx.ui.graphics)
    implementation(libs.androidx.ui.tooling.preview)
    implementation(libs.androidx.material3)
    implementation(libs.kotlinx.coroutines.android)
    implementation(libs.androidx.datastore.preferences)
    implementation(libs.google.gson)

    debugImplementation(libs.androidx.ui.tooling)
}
