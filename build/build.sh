#!/bin/bash
set -euo pipefail

# Setup environment and directories
CALLER_DIR=$(pwd -P)
SCRIPT_PATH=$(readlink -f "$0")
SCRIPT_DIR=$(dirname "$SCRIPT_PATH")
cd "$SCRIPT_DIR" || exit

# Global settings
# scoop install godot-mono
# scoop update godot-mono
STEAMCMD_BIN=

find_godot_on_path() {
    local candidate resolved

    for candidate in godot-mono godot4-mono godot godot4 godot-mono.exe godot4-mono.exe godot.exe godot4.exe; do
        resolved=$(command -v "$candidate" 2>/dev/null || true)
        if [ -n "$resolved" ] && [ -f "$resolved" ] && [ -x "$resolved" ]; then
            printf '%s\n' "$resolved"
            return 0
        fi
    done

    return 1
}

resolve_godot_binary() {
    local candidate resolved

    if [ -n "${GODOT_BIN:-}" ]; then
        candidate=$GODOT_BIN
        if [[ "$candidate" =~ ^[[:alpha:]]:[\\/] ]] && command -v cygpath >/dev/null 2>&1; then
            candidate=$(cygpath -u "$candidate")
        fi
        if [[ "$candidate" = /* ]]; then
            resolved=$candidate
        elif [ -f "$CALLER_DIR/$candidate" ]; then
            resolved="$CALLER_DIR/$candidate"
        elif [ -f "$SCRIPT_DIR/$candidate" ]; then
            resolved="$SCRIPT_DIR/$candidate"
        else
            resolved=$(command -v "$candidate" 2>/dev/null || true)
        fi

        if [ -z "$resolved" ] || [ ! -f "$resolved" ] || [ ! -x "$resolved" ]; then
            echo "⚠️ GODOT_BIN is not a usable executable: $candidate; searching PATH." >&2
            resolved=$(find_godot_on_path || true)
            if [ -z "$resolved" ]; then
                echo "❌ Godot executable not found. Set GODOT_BIN to a valid executable or add Godot to PATH." >&2
                return 1
            fi
        fi
    else
        resolved=$(find_godot_on_path || true)

        if [ -z "$resolved" ]; then
            echo "❌ Godot executable not found. Set GODOT_BIN or add Godot to PATH." >&2
            return 1
        fi
    fi

    realpath "$resolved"
}

GODOT_BIN=$(resolve_godot_binary)

if [ -n "${STEAMCMD:-}" ]; then
    if [ -f "$STEAMCMD" ]; then
        STEAMCMD_BIN="$STEAMCMD"
    else
        STEAMCMD_BIN=$(command -v "$STEAMCMD" 2>/dev/null || true)
    fi
    if [ -z "$STEAMCMD_BIN" ] || [ ! -x "$STEAMCMD_BIN" ]; then
        echo "❌ SteamCMD executable not found or not executable: $STEAMCMD"
        exit 1
    fi
fi

# Generic Godot build function
# Usage: build_godot "Export Name" "directory_path" "binary_name"
build_godot() {
    local EXPORT_NAME=$1
    local EXPORT_DIR=$2
    local BINARY_NAME=$3
    
    mkdir -p "$EXPORT_DIR"
    local OUTPUT_PATH
    OUTPUT_PATH=$(realpath -m "$EXPORT_DIR/$BINARY_NAME")

    echo "------------------------------------------------"
    echo "🚀 Starting Godot $EXPORT_NAME export..."
    
    if "$GODOT_BIN" --path ../ --quiet --headless --export-release "$EXPORT_NAME" "$OUTPUT_PATH"; then
        if [ ! -e "$OUTPUT_PATH" ]; then
            echo "❌ Godot $EXPORT_NAME export completed without creating $OUTPUT_PATH"
            return 1
        fi
        echo "✅ Godot $EXPORT_NAME build SUCCEEDED!"
    else
        local exit_code=$?
        echo "❌ Godot $EXPORT_NAME build FAILED!"
        return "$exit_code"
    fi
}

# Steam specific build function
build_steam() {
    echo "📦 Starting Steam build..."
    local APP_VDF
    APP_VDF=$(realpath "./steam/playtest_app.vdf")

    if "$STEAMCMD_BIN" +login marble_game_developer +run_app_build "$APP_VDF" +quit; then
        echo "✅ Steam build SUCCEEDED!"
    else
        local exit_code=$?
        echo "❌ Steam build FAILED!"
        return "$exit_code"
    fi
}

# --- MAIN EXECUTION ---
echo "Running tests"
if (cd .. && "$GODOT_BIN" --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://src -c --ignoreHeadlessMode); then
    echo "✅ Tests Passed"
else
    TEST_EXIT_CODE=$?
    if [ "$TEST_EXIT_CODE" -eq 101 ]; then
        echo "⚠️ Tests completed with orphan-node warnings."
    else
        echo "❌ Tests FAILED with exit code $TEST_EXIT_CODE!"
        exit "$TEST_EXIT_CODE"
    fi
fi

if [ -n "$STEAMCMD_BIN" ]; then
    echo "⚙️ Running pre-build scripts..."
    ./scripts/pre-build.sh
fi

# Build each platform
build_godot "Windows Desktop" "./godot/exports/win-64" "marblegame.exe"
build_godot "Linux" "./godot/exports/linux-x64" "marblegame.x86_64"
build_godot "macOS" "./godot/exports/macOS" "marblegame.app"

# Finalize with Steam when configured
if [ -n "$STEAMCMD_BIN" ]; then
    build_steam
else
    echo "Skipping Steam deployment because STEAMCMD is not set."
fi

echo "------------------------------------------------"
echo "🎉 All builds completed successfully!"
