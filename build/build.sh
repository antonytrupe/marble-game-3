#!/usr/bin/env bash

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P) || exit 1
PROJECT_ROOT=$(CDPATH= cd "$SCRIPT_DIR/.." && pwd -P) || exit 1
GODOT_BIN='godot-mono'
SKIP_STEAM_PUBLISH=false

while [ "$#" -gt 0 ]; do
    case "$1" in
        --skip-steam-publish)
            SKIP_STEAM_PUBLISH=true
            ;;
        *)
            printf 'Unknown option: %s\nUsage: %s [--skip-steam-publish]\n' "$1" "$0" >&2
            exit 2
            ;;
    esac
    shift
done

cd "$PROJECT_ROOT" || exit 1

case "$GODOT_BIN" in
    */*)
        if [ ! -f "$GODOT_BIN" ]; then
            printf 'Godot executable not found: %s\n' "$GODOT_BIN" >&2
            exit 1
        fi
        GODOT_BIN=$(CDPATH= cd "$(dirname "$GODOT_BIN")" && pwd -P)/$(basename "$GODOT_BIN")
        ;;
    *)
        GODOT_BIN_PATH=$(command -v "$GODOT_BIN" 2>/dev/null) || {
            printf 'Godot executable not found in PATH: %s\n' "$GODOT_BIN" >&2
            exit 1
        }
        GODOT_BIN=$GODOT_BIN_PATH
        ;;
esac

if [ ! -x "$GODOT_BIN" ]; then
    printf 'Godot executable is not executable: %s\n' "$GODOT_BIN" >&2
    exit 1
fi

echo 'Running tests'
"$GODOT_BIN" --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://src -c --ignoreHeadlessMode
TEST_EXIT_CODE=$?
if [ "$TEST_EXIT_CODE" -ne 0 ]; then
    printf 'Tests failed with exit code %s.\n' "$TEST_EXIT_CODE" >&2
    exit 1
fi
echo 'Tests passed'

build_godot() {
    local export_name=$1
    local binary_name=$2
    local staging_dir=''
    local output_path
    local export_dir="$PROJECT_ROOT/build/godot/exports"

    echo "Starting Godot $export_name export..."
    if [ "$export_name" = 'macOS' ]; then
        staging_dir=$(mktemp -d "${TMPDIR:-/tmp}/marble-game-3.XXXXXX") || {
            echo 'Could not create temporary macOS export directory.' >&2
            return 1
        }
        output_path="$staging_dir/$binary_name"
        if ! "$GODOT_BIN" --headless --path . --export-release "$export_name" "$output_path"; then
            rm -rf "$staging_dir"
            printf 'Godot export failed for preset %s.\n' "$export_name" >&2
            return 1
        fi

        mkdir -p "$export_dir/macOS" || {
            rm -rf "$staging_dir"
            return 1
        }
        rm -rf "$export_dir/macOS/$binary_name" "$export_dir/macOS/marblegame.command"
        if ! mv "$output_path" "$export_dir/macOS/"; then
            rm -rf "$staging_dir"
            echo 'Could not move the macOS app bundle into the export directory.' >&2
            return 1
        fi
        if ! mv "$staging_dir/marblegame.command" "$export_dir/macOS/"; then
            rm -rf "$export_dir/macOS/$binary_name" "$staging_dir"
            echo 'Could not move the macOS launcher into the export directory.' >&2
            return 1
        fi
        rm -rf "$staging_dir"
    else
        if ! "$GODOT_BIN" --headless --path . --export-release "$export_name"; then
            printf 'Godot export failed for preset %s.\n' "$export_name" >&2
            return 1
        fi
    fi

    printf 'Godot %s export succeeded.\n' "$export_name"
}

build_godot 'Windows Desktop' 'marblegame.exe' || exit 1
build_godot 'Linux' 'marblegame.x86_64' || exit 1
build_godot 'macOS' 'marblegame.app' || exit 1

if [ "$SKIP_STEAM_PUBLISH" = false ]; then
    if [ -z "${STEAMCMD:-}" ]; then
        echo 'Set STEAMCMD to the SteamCMD executable before publishing.' >&2
        exit 1
    fi

    case "$STEAMCMD" in
        */*)
            STEAMCMD_PATH=$STEAMCMD
            ;;
        *)
            STEAMCMD_PATH=$(command -v "$STEAMCMD" 2>/dev/null) || {
                printf 'SteamCMD executable not found: %s\n' "$STEAMCMD" >&2
                exit 1
            }
            ;;
    esac
    if [ ! -f "$STEAMCMD_PATH" ] || [ ! -x "$STEAMCMD_PATH" ]; then
        printf 'SteamCMD executable not found or not executable: %s\n' "$STEAMCMD_PATH" >&2
        exit 1
    fi

    sh "$SCRIPT_DIR/scripts/pre-build.sh" || exit 1
    "$STEAMCMD_PATH" +login marble_game_developer +run_app_build "$SCRIPT_DIR/steam/playtest_app.vdf" +quit
    STEAM_EXIT_CODE=$?
    if [ "$STEAM_EXIT_CODE" -ne 0 ]; then
        printf 'SteamCMD upload failed with exit code %s.\n' "$STEAM_EXIT_CODE" >&2
        exit 1
    fi
fi

echo 'All builds completed successfully.'
