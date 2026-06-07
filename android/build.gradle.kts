allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Root deployment alignment — compileSdk 35 (plugin requirement), targetSdk 34.
extra["foodTrackerCompileSdk"] = 35
extra["foodTrackerTargetSdk"] = 34

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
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
