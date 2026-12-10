#!/bin/sh
set -e

THIS_FILE="$(readlink "$0" | realpath "$0")"
TESTS_DIR="$(dirname "$THIS_FILE")"
FIXTURES="$TESTS_DIR/fixtures"

# execute tool from the directory of this file by default
cd "$TESTS_DIR" || exit 1

# "stable" is a gdvm alias for the latest stable release; pass a version as $1 to override
VERSION="${1:-stable}"

GODOT=${GODOT:-"gdvm run --force $VERSION --"}

$GODOT \
  --headless \
  --path "../" \
  --script "$(realpath "./test_runner.gd")" \
