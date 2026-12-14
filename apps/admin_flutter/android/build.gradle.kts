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
    val applyCompileSdk36 = {
        val androidExtension = extensions.findByName("android")
        if (androidExtension != null) {
            val setter = androidExtension.javaClass.methods.firstOrNull {
                (it.name == "setCompileSdkVersion" || it.name == "setCompileSdk") &&
                    it.parameterCount == 1
            }
            if (setter != null) {
                try {
                    setter.invoke(androidExtension, 36)
                } catch (e: Exception) {
                    logger.warn("Could not set compileSdk on ${project.name}: ${e.message}")
                }
            }
        }
    }
    // evaluationDependsOn(":app") above can leave some subprojects already
    // evaluated by the time this action runs, and Gradle forbids registering
    // afterEvaluate then; apply immediately in that case.
    if (state.executed) {
        applyCompileSdk36()
    } else {
        afterEvaluate { applyCompileSdk36() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
