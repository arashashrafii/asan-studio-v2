allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// file_picker 8.3.7 compiles against android-34, but its
// flutter_plugin_android_lifecycle dependency requires compileSdk >= 36
// (Flutter 3.50's default), which AGP enforces via AAR metadata checks.
// Align every Android subproject to compileSdk 36. Reflection is used so
// this works across AGP versions (setCompileSdkVersion vs setCompileSdk)
// without importing AGP extension types into the root build script.
subprojects {
    afterEvaluate {
        val androidExtension = extensions.findByName("android") ?: return@afterEvaluate
        val setter = androidExtension.javaClass.methods.firstOrNull {
            (it.name == "setCompileSdkVersion" || it.name == "setCompileSdk") &&
                it.parameterCount == 1
        } ?: return@afterEvaluate
        try {
            setter.invoke(androidExtension, 36)
        } catch (e: Exception) {
            logger.warn("Could not set compileSdk on ${project.name}: ${e.message}")
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
