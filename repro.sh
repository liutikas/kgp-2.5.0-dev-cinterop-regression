#!/usr/bin/env bash
set -euo pipefail

KOTLIN_VERSION="${1:-2.5.20-dev-7447}"
GRADLE_CMD="${GRADLE_CMD:-./gradlew}"
EXTRA_ARGS=("${@:2}")

echo "=== Testing Kotlin $KOTLIN_VERSION ==="
rm -rf build .gradle/configuration-cache

echo "--- Run 1: clean build (stores configuration cache before libsample.a / sample.def exist) ---"
$GRADLE_CMD -PkotlinVersion="$KOTLIN_VERSION" -PccKey=1 :cinteropSampleLinuxArm64 --configuration-cache "${EXTRA_ARGS[@]}"

echo "--- Run 2: no input changes, configuration cache miss (-PccKey=2) ---"
RUN2_OUT="$($GRADLE_CMD -PkotlinVersion="$KOTLIN_VERSION" -PccKey=2 :cinteropSampleLinuxArm64 --configuration-cache --info "${EXTRA_ARGS[@]}" 2>&1)"
echo "$RUN2_OUT" | grep -E "Configuration cache|Task ':cinteropSampleLinuxArm64' is not up-to-date|> Task :cinteropSampleLinuxArm64|staticLibraryFiles" || true

if echo "$RUN2_OUT" | grep -q "> Task :cinteropSampleLinuxArm64 UP-TO-DATE"; then
    echo "PASS: :cinteropSampleLinuxArm64 was UP-TO-DATE on Run 2 (Kotlin $KOTLIN_VERSION)"
else
    echo "FAIL: :cinteropSampleLinuxArm64 was NOT UP-TO-DATE on Run 2 (Kotlin $KOTLIN_VERSION)"
    exit 1
fi
