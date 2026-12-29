plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Package only the browser distribution, without copying generated code into Git.
val globeDir = rootProject.projectDir.resolve("../globe")
val scene = tasks.register<Exec>("buildScene") {
    workingDir(globeDir)
    inputs.files(globeDir.resolve("scene.js"), globeDir.resolve("picking.mjs"), globeDir.resolve("metrics.js"), globeDir.resolve("package-lock.json"))
    val bundle = layout.buildDirectory.file("scene/scene.js")
    outputs.file(bundle)
    commandLine("node_modules/.bin/esbuild", "scene.js", "--bundle", "--minify",
        "--define:CESIUM_BASE_URL=\"cesium/\"", "--outfile=${bundle.get().asFile}")
}
val globeAssets = tasks.register<Sync>("bundleGlobe") {
    val cesium = globeDir.resolve("node_modules/cesium")
    from(globeDir) {
        include("index.html")
        into("globe")
    }
    from(scene) { into("globe") }
    from(cesium.resolve("Build/Cesium")) {
        include("Assets/**", "Widgets/**", "Workers/**", "ThirdParty/**")
        into("globe/cesium")
    }
    from(cesium) {
        include("LICENSE.md", "ThirdParty.json")
        into("globe/cesium")
    }
    into(layout.buildDirectory.dir("generated/globeAssets"))
    doFirst {
        check(cesium.resolve("Build/Cesium/Cesium.js").isFile) {
            "Run npm ci --prefix globe --ignore-scripts before building Android."
        }
    }
}

dependencies {
    implementation("androidx.webkit:webkit:1.18.0")
    testImplementation("junit:junit:4.13.2")
}

tasks.named("preBuild").configure { dependsOn(globeAssets) }

android {
    sourceSets.getByName("main").assets.srcDir(layout.buildDirectory.dir("generated/globeAssets").get().asFile)
    namespace = "io.github.morre95.gods_dart_view"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "io.github.morre95.gods_dart_view"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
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
