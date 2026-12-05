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

// Lint-vital crashes inside dependency modules on CI (JavaDocParser); it adds nothing to a debug-signed APK.
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital") || name == "lintAnalyzeRelease") {
            enabled = false
        }
    }
}
