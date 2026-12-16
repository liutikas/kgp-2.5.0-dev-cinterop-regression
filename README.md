# KGP `2.5.20-dev-7447` regression: `CInteropProcess.staticLibraryFiles` breaks UP-TO-DATE checks with Gradle Configuration Cache

Regression introduced in Kotlin Gradle Plugin `2.5.20-dev-7447` (does **not** reproduce on `2.5.0`, and does **not** reproduce with `--no-configuration-cache`).

## Environment
- Kotlin Gradle Plugin: `2.5.20-dev-7447` (working on `2.5.0`)
- Gradle: `9.9.2` (wrapper included)
- Gradle Configuration Cache: enabled (`org.gradle.configuration-cache=true`)
- Host OS: Linux x86_64 (target `linuxArm64`)

## How to reproduce

Run the included script:

```bash
./repro.sh 2.5.20-dev-7447   # fails: :cinteropSampleLinuxArm64 is NOT UP-TO-DATE on Run 2
./repro.sh 2.5.0             # passes: :cinteropSampleLinuxArm64 is UP-TO-DATE on Run 2
```

Or run the commands manually:

```bash
rm -rf build .gradle/configuration-cache
./gradlew -PkotlinVersion=2.5.20-dev-7447 -PccKey=1 :cinteropSampleLinuxArm64 --configuration-cache
./gradlew -PkotlinVersion=2.5.20-dev-7447 -PccKey=2 :cinteropSampleLinuxArm64 --configuration-cache --info
```

It also reproduces when `build/cinterop/sample.def` already exists and only `build/native/libsample.a` is missing before Run 1 (e.g., `rm -f build/native/libsample.a && rm -rf .gradle/configuration-cache`).

## Expected behavior

On Run 2 (no inputs changed, only a configuration cache miss via `-PccKey=2`), `:cinteropSampleLinuxArm64` is `UP-TO-DATE` (as it is on Kotlin `2.5.0`, and on `2.5.20-dev-7447` with `--no-configuration-cache`).

## Actual behavior (`2.5.20-dev-7447`)

```text
> Task :cinteropSampleLinuxArm64
Task ':cinteropSampleLinuxArm64' is not up-to-date because:
  Input property 'staticLibraryFiles$kotlin_gradle_plugin_common' file .../build/native/libsample.a has been added.
Configuration cache entry stored.
```

## Root cause

In `org/jetbrains/kotlin/gradle/targets/native/tasks/KotlinNativeTasks.kt` (added for KT-89558):

```kotlin
@get:InputFiles
@get:PathSensitive(PathSensitivity.RELATIVE)
internal val staticLibraryFiles: ConfigurableFileCollection =
    objectFactory.fileCollection().from({ resolveStaticLibraries() })
```

When Gradle serializes `staticLibraryFiles` into the Configuration Cache on Run 1, it evaluates the `resolveStaticLibraries()` lambda during serialization (before upstream tasks run):

- If `definitionFile` doesn't exist yet (line 1043: `takeIf { it.exists() }`), `readDefFileConfig()` returns `null`.
- If the `.a` archive doesn't exist yet (line 1013: `firstOrNull { it.exists() }?.takeIf { it.isFile }`), it is filtered out.

So Run 1 serializes `staticLibraryFiles` as `[]` and records `[]` in `:cinteropSampleLinuxArm64`'s execution history (even though `:produceStaticLib` creates `libsample.a` before `:cinteropSampleLinuxArm64` executes). On Run 2, a configuration cache miss re-evaluates `resolveStaticLibraries()` after `libsample.a` exists on disk, sees `[build/native/libsample.a]`, and marks the task out-of-date with `...libsample.a has been added`.

*(Note: `apiNotesFiles` at line 852 / `resolveApiNotesFiles()` for KT-92210 uses the same `objectFactory.fileCollection().from({ ... })` + `isFile` filter pattern and is likely affected the same way.)*
