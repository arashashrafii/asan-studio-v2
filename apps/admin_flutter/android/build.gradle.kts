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
// Project.afterEvaluate cannot be used reliably here: with
// evaluationDependsOn(":app") above, subprojects may already be evaluated
// when a root-script subprojects{} action runs, and registering
// afterEvaluate then throws; applying immediately runs before
// file_picker's body sets compileSdk 34. A ProjectEvaluationListener
// registered on the Gradle instance fires after every project's
// evaluation regardless of ordering. It is registered via a dynamic proxy
// to avoid referencing AGP/internal ProjectState types from the build
// script. Reflection is used for the setter so this works across AGP
// versions (setCompileSdkVersion vs setCompileSdk).
val compileSdkEvaluationListener = java.lang.reflect.Proxy.newProxyInstance(
    org.gradle.api.ProjectEvaluationListener::class.java.classLoader,
    arrayOf(org.gradle.api.ProjectEvaluationListener::class.java),
    java.lang.reflect.InvocationHandler { proxy, method, args ->
        // Object methods are dispatched through the proxy handler too;
        // returning null for hashCode() NPEs inside Gradle's listener list.
        when (method.name) {
            "hashCode" -> return@InvocationHandler System.identityHashCode(proxy)
            "equals" -> return@InvocationHandler proxy === args?.firstOrNull()
            "toString" -> return@InvocationHandler "AsanStudioCompileSdkListener"
        }
        if (method.name == "afterEvaluate" && !args.isNullOrEmpty()) {
            val project = args[0] as org.gradle.api.Project
            if (project != rootProject) {
                val androidExtension = project.extensions.findByName("android")
                if (androidExtension != null) {
                    val methods = androidExtension.javaClass.methods
                    val setters = methods.filter {
                        (it.name == "setCompileSdkVersion" || it.name == "setCompileSdk") &&
                            it.parameterCount == 1
                    }
                    val getter = methods.firstOrNull {
                        (it.name == "getCompileSdkVersion" || it.name == "getCompileSdk") &&
                            it.parameterCount == 0
                    }
                    fun readSdk(): String = try {
                        val value = getter?.invoke(androidExtension)
                        "${getter?.name}=$value(${value?.javaClass?.name})"
                    } catch (e: Exception) {
                        "getter failed: ${e.message}"
                    }
                    val candidates = setters.joinToString("; ") { setter ->
                        "${setter.name}(${setter.parameterTypes.joinToString(",") { it.name }})"
                    }
                    val before = readSdk()
                    var result = "no setter applied; candidates=[$candidates] before=$before"
                    for (setter in setters) {
                        val paramType = setter.parameterTypes[0]
                        val arg: Any? = when {
                            paramType == java.lang.Integer.TYPE ||
                                paramType == java.lang.Integer::class.java -> 36
                            paramType == java.lang.String::class.java -> "36"
                            paramType == java.lang.Object::class.java -> 36
                            else -> try {
                                try {
                                    paramType.getConstructor(
                                        java.lang.Integer.TYPE
                                    ).newInstance(36)
                                } catch (e: Exception) {
                                    val factory = paramType.methods.firstOrNull {
                                        (it.name == "valueOf" || it.name == "fromApiLevel") &&
                                            it.parameterCount == 1 &&
                                            it.parameterTypes[0] == java.lang.Integer.TYPE
                                    }
                                    factory?.invoke(null, 36)
                                }
                            } catch (e: Exception) {
                                null
                            }
                        }
                        if (arg == null) continue
                        try {
                            setter.invoke(androidExtension, arg)
                            result =
                                "set via ${setter.name}(${paramType.name}), before=$before after=${readSdk()}"
                            break
                        } catch (e: Exception) {
                            result =
                                "setter ${setter.name}(${paramType.name}) failed: ${e.message}; candidates=[$candidates] before=$before"
                        }
                    }
                    println("AsanStudio compileSdk override [${project.name}]: $result")
                }
            }
        }
        null
    },
)
gradle.addProjectEvaluationListener(
    compileSdkEvaluationListener as org.gradle.api.ProjectEvaluationListener
)

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
