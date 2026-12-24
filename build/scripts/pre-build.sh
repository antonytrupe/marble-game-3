#!/bin/sh

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd -P) || exit 1
PROJECT_ROOT=$(CDPATH= cd "$SCRIPT_DIR/../.." && pwd -P) || exit 1
VERSION_FILE="$PROJECT_ROOT/build_number.txt"

if [ ! -f "$VERSION_FILE" ]; then
    printf 'Build number file not found: %s\n' "$VERSION_FILE" >&2
    exit 1
fi

CURRENT_VERSION=$(cat "$VERSION_FILE")
case "$CURRENT_VERSION" in
    ''|*[!0-9]*)
        printf 'Invalid build number in %s: %s\n' "$VERSION_FILE" "$CURRENT_VERSION" >&2
        exit 1
        ;;
esac

NEW_VERSION=$((CURRENT_VERSION + 1))
printf '%s\n' "$NEW_VERSION" > "$VERSION_FILE"
printf 'Build number incremented to %s\n' "$NEW_VERSION"
