#!/usr/bin/env bash
set -euo pipefail

KOTLIN_VERSION="${1:-2.5.20-dev-8470}"
GRADLE_CMD="${GRADLE_CMD:-./gradlew}"
EXTRA_ARGS=("${@:2}")

run_case() {
    local label="$1"
    local prep="$2"
    echo "=== Kotlin $KOTLIN_VERSION: $label ==="
    eval "$prep"

    echo "--- Run 1 ---"
    if ! $GRADLE_CMD -PkotlinVersion="$KOTLIN_VERSION" :cinteropSampleLinuxArm64 --configuration-cache "${EXTRA_ARGS[@]}"; then
        echo "ERROR: Run 1 failed ($label)"
        return 2
    fi

    echo "--- Run 2 (identical command) ---"
    local out
    if ! out="$($GRADLE_CMD -PkotlinVersion="$KOTLIN_VERSION" :cinteropSampleLinuxArm64 --configuration-cache --info "${EXTRA_ARGS[@]}" 2>&1)"; then
        echo "$out"
        echo "ERROR: Run 2 failed ($label)"
        return 2
    fi
    echo "$out" | grep -E "Calculating task graph|Reusing configuration cache|Configuration cache entry|Task ':cinteropSampleLinuxArm64' is not up-to-date|> Task :cinteropSampleLinuxArm64|staticLibraryFiles" || true

    local ok=1
    if ! echo "$out" | grep -q "Reusing configuration cache."; then
        echo "FAIL: Configuration cache was NOT reused on Run 2 ($label)"
        ok=0
    fi
    if ! echo "$out" | grep -q "> Task :cinteropSampleLinuxArm64 UP-TO-DATE"; then
        echo "FAIL: :cinteropSampleLinuxArm64 was NOT UP-TO-DATE on Run 2 ($label)"
        ok=0
    fi
    if [ "$ok" -eq 1 ]; then
        echo "PASS: CC reused and :cinteropSampleLinuxArm64 UP-TO-DATE ($label)"
    else
        return 1
    fi
}

status=0
run_case "clean build" "rm -rf build .gradle/configuration-cache" || status=1
run_case "delete only libsample.a" "rm -f build/native/libsample.a && rm -rf .gradle/configuration-cache" || status=1
exit "$status"
