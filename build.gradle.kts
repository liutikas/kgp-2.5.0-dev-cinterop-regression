import org.gradle.api.DefaultTask
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.RegularFileProperty
import org.gradle.api.tasks.InputFile
import org.gradle.api.tasks.Internal
import org.gradle.api.tasks.OutputFile
import org.gradle.api.tasks.PathSensitive
import org.gradle.api.tasks.PathSensitivity
import org.gradle.api.tasks.TaskAction
import org.gradle.work.DisableCachingByDefault

plugins {
    kotlin("multiplatform")
}

// Read an optional Gradle property at configuration time so callers can trigger a configuration
// cache miss on the second build (e.g. -PccKey=2), matching AndroidX's verifyUpToDate harness.
providers.gradleProperty("ccKey").orNull

@DisableCachingByDefault(because = "Reproducer task")
abstract class ProduceStaticLibTask : DefaultTask() {
    @get:OutputFile
    abstract val outputFile: RegularFileProperty

    @TaskAction
    fun produce() {
        val out = outputFile.get().asFile
        out.parentFile.mkdirs()
        // Minimal valid Unix ar archive header so no C toolchain is required.
        out.writeText("!<arch>\n")
    }
}

@DisableCachingByDefault(because = "Reproducer task")
abstract class CreateDefFileTask : DefaultTask() {
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val originalDef: RegularFileProperty

    @get:InputFile
    @get:PathSensitive(PathSensitivity.NAME_ONLY)
    abstract val archiveFile: RegularFileProperty

    @get:Internal
    abstract val projectDirPath: DirectoryProperty

    @get:OutputFile
    abstract val outputFile: RegularFileProperty

    @TaskAction
    fun generate() {
        val archive = archiveFile.get().asFile
        val relDir = archive.parentFile.canonicalFile.relativeTo(projectDirPath.get().asFile.canonicalFile)
        val out = outputFile.get().asFile
        out.parentFile.mkdirs()
        out.writeText(
            listOf(
                originalDef.get().asFile.readText(),
                "libraryPaths=\"$relDir\"",
                "staticLibraries=${archive.name}",
            ).joinToString("\n")
        )
    }
}

val produceStaticLib = tasks.register<ProduceStaticLibTask>("produceStaticLib") {
    outputFile.set(layout.buildDirectory.file("native/libsample.a"))
}

val createDefFile = tasks.register<CreateDefFileTask>("createDefFile") {
    originalDef.set(layout.projectDirectory.file("src/nativeInterop/cinterop/sample.def"))
    archiveFile.set(produceStaticLib.flatMap { it.outputFile })
    projectDirPath.set(layout.projectDirectory)
    outputFile.set(layout.buildDirectory.file("cinterop/sample.def"))
}

kotlin {
    linuxArm64 {
        compilations.getByName("main") {
            cinterops.register("sample") {
                definitionFile.set(createDefFile.flatMap { it.outputFile })
                includeDirs(layout.projectDirectory.dir("src/nativeInterop/cinterop"))
            }
        }
    }
}
