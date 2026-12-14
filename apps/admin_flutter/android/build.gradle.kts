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
// Align every Android subproject to compileSdk 36.
//
// gradle.afterProject is used instead of Project.afterEvaluate: with
// evaluationDependsOn(":app") above, subprojects may already be evaluated
// when a root-script subprojects{} action runs, and registering
// afterEvaluate then throws. afterProject fires after each project's
// evaluation regardless of ordering. Reflection is used for the setter so
// this works across AGP versions (setCompileSdkVersion vs setCompileSdk)
// without importing AGP extension types into the root build script.
gradle.afterProject { project ->
    if (project == rootProject) return@afterProject
    val androidExtension = project.extensions.findByName("android") ?: return@afterProject
    val methods = androidExtension.javaClass.methods
    val setter = methods.firstOrNull {
        (it.name == "setCompileSdkVersion" || it.name == "setCompileSdk") &&
            it.parameterCount == 1
    }
    val getter = methods.firstOrNull {
        (it.name == "getCompileSdkVersion" || it.name == "getCompileSdk") &&
            it.parameterCount == 0
    }
    val before = try {
        getter?.invoke(androidExtension)?.toString()
    } catch (e: Exception) {
        "getter failed: ${e.message}"
    }
    var result = "setter not found"
    if (setter != null) {
        result = try {
            setter.invoke(androidExtension, 36)
            val after = try {
                getter?.invoke(androidExtension)?.toString()
            } catch (e: Exception) {
                "getter failed: ${e.message}"
            }
            "set via ${setter.name}, before=$before after=$after"
        } catch (e: Exception) {
            "setter ${setter.name} failed: ${e.message}"
        }
    }
    println("AsanStudio compileSdk override [${project.name}]: $result")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
