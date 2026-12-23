#!/bin/sh
set -e

THIS_FILE="$(readlink "$0" | realpath "$0")"
TESTS_DIR="$(dirname "$THIS_FILE")"
FIXTURES="$TESTS_DIR/fixtures"

# execute tool from the directory of this file by default
cd "$TESTS_DIR" || exit 1

# "stable" is a gdvm alias for the latest stable release; pass a version as $1 to override
VERSION="${1:-stable}"

# Isolate EditorSettings (and user://) in a disposable directory so tests never
# read or write the developer's real editor settings. gdvm passes the environment
# through to Godot.
TEST_TMP="$(mktemp -d)"
trap 'rm -rf "$TEST_TMP"' EXIT
mkdir -p "$TEST_TMP/cfg" "$TEST_TMP/data" "$TEST_TMP/appdata"
export XDG_CONFIG_HOME="$TEST_TMP/cfg"
export XDG_DATA_HOME="$TEST_TMP/data"
export APPDATA="$TEST_TMP/appdata"

GODOT=${GODOT:-"gdvm run --force $VERSION --"}

$GODOT \
  --headless \
  --editor \
  --path "../" \
  --script "$(realpath "./test_runner.gd")" \
