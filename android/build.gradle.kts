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

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// Lint v release buildu padá na chybách v pluginech (bug lintu) – kontrolu vypneme.
subprojects {
    tasks.matching { it.name.startsWith("lintVital") }.configureEach { enabled = false }
}

// Starší pluginy (flutter_blue_plus) se kompilují proti Android 33, ale novější
// knihovny AndroidX vyžadují aspoň 34 – zvedneme compileSdk všem pluginům.
subprojects {
    val bump: Project.() -> Unit = {
        val android = extensions.findByName("android")
        if (android is com.android.build.api.dsl.LibraryExtension) {
            if ((android.compileSdk ?: 0) < 36) android.compileSdk = 36
        }
    }
    if (state.executed) bump() else afterEvaluate { bump() }
}
