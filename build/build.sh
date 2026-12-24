#!/bin/bash

# Setup environment and directories
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd -P)
cd "$SCRIPT_DIR" || exit

# Global settings
# scoop install godot-mono
# scoop update godot-mono
GODOT_BIN=${GODOT_BIN:-"godot-mono"}

# Resolve GODOT_BIN to a full path if it's just a command name
if ! [ -f "$GODOT_BIN" ]; then
    GODOT_BIN_PATH=$(which "$GODOT_BIN" 2>/dev/null || command -v "$GODOT_BIN" 2>/dev/null)
    if [ -n "$GODOT_BIN_PATH" ]; then
        GODOT_BIN="$GODOT_BIN_PATH"
    fi
fi

# Generic Godot build function
# Usage: build_godot "Export Name" "directory_path" "binary_name"
build_godot() {
    local EXPORT_NAME=$1
    local EXPORT_DIR=$2
    local BINARY_NAME=$3
    local STAGING_DIR=""

    mkdir -p "$EXPORT_DIR"
    if [ "$EXPORT_NAME" = "macOS" ]; then
        STAGING_DIR=$(mktemp -d)
        if [ $? -ne 0 ]; then
            echo "❌ Could not create temporary macOS export directory!"
            exit 1
        fi
        local OUTPUT_PATH="$STAGING_DIR/$BINARY_NAME"
    else
        local OUTPUT_PATH="$PWD/$EXPORT_DIR/$BINARY_NAME"
    fi

    echo "------------------------------------------------"
    echo "🚀 Starting Godot $EXPORT_NAME export..."
    
    # Execute Godot export command
    "$GODOT_BIN" --path ../ --quiet --headless --export-release "$EXPORT_NAME" "$OUTPUT_PATH"

    if [ $? -eq 0 ]; then
        if [ "$EXPORT_NAME" = "macOS" ]; then
            rm -rf "$EXPORT_DIR/$BINARY_NAME" "$EXPORT_DIR/marblegame.command"
            mv "$OUTPUT_PATH" "$EXPORT_DIR/$BINARY_NAME"
            if [ $? -ne 0 ]; then
                rm -rf "$STAGING_DIR"
                echo "❌ Could not move the macOS app bundle into the export directory!"
                exit 1
            fi
            mv "$STAGING_DIR/marblegame.command" "$EXPORT_DIR/marblegame.command"
            if [ $? -ne 0 ]; then
                rm -rf "$EXPORT_DIR/$BINARY_NAME" "$STAGING_DIR"
                echo "❌ Could not move the macOS launcher into the export directory!"
                exit 1
            fi
            rm -rf "$STAGING_DIR"
        fi
        echo "✅ Godot $EXPORT_NAME build SUCCEEDED!"
    else
        if [ -n "$STAGING_DIR" ]; then
            rm -rf "$STAGING_DIR"
        fi
        echo "❌ Godot $EXPORT_NAME build FAILED!"
        exit 1
    fi
}

# Steam specific build function
build_steam() {
    echo "------------------------------------------------"
    if [ -x "./scripts/pre-build.sh" ]; then
        echo "⚙️ Running pre-build scripts..."
        ./scripts/pre-build.sh || exit 1
    fi

    echo "📦 Starting Steam build..."
    local APP_VDF="$SCRIPT_DIR/steam/playtest_app.vdf"

    # STEAMCMD must be defined in your environment
    if [ -z "$STEAMCMD" ]; then
        echo "❌ STEAMCMD environment variable is not set!"
        exit 1
    fi

    "$STEAMCMD" +login marble_game_developer +run_app_build "$APP_VDF" +quit

    if [ $? -eq 0 ]; then
        echo "✅ Steam build SUCCEEDED!"
    else
        echo "❌ Steam build FAILED!"
        exit 1
    fi
}

# --- MAIN EXECUTION ---
echo "running tests"
(cd .. && ./addons/gdUnit4/runtest.sh --godot_binary "$GODOT_BIN" -a res://src)
TEST_EXIT_CODE=$?
if [ $TEST_EXIT_CODE -ne 0 ] && [ $TEST_EXIT_CODE -ne 101 ]; then
    echo "❌ Tests FAILED with exit code $TEST_EXIT_CODE!"
    exit 1
fi
echo "✅ Tests Passed"

# Build each platform
build_godot "Windows Desktop" "./godot/exports/win-64" "marblegame.exe"
build_godot "Linux" "./godot/exports/linux-x64" "marblegame.x86_64"
build_godot "macOS" "./godot/exports/macOS" "marblegame.app"

# Finalize with Steam
build_steam

echo "------------------------------------------------"
echo "🎉 All builds completed successfully!"
