#!/bin/sh
set -e

THIS_FILE="$(readlink "$0" | realpath "$0")"
TESTS_DIR="$(dirname "$THIS_FILE")"
FIXTURES="$TESTS_DIR/fixtures"
LOG="$TESTS_DIR/e2e-build.log"

# execute tool from the directory of this file by default
cd "$TESTS_DIR" || exit 1

# "stable" is a gdvm alias for the latest stable release; pass a version as $1 to override
VERSION="${1:-stable}"

GODOT=${GODOT:-"gdvm run --force $VERSION --"}

# copy current version into the e2e folder
rm -fr ./fixtures/e2e/Pocket-Godot/addons/shipthis-v2/
cp -r ../addons/shipthis-v2/ ./fixtures/e2e/Pocket-Godot/addons/

# godot's CI is kinda unreliable, so we test trice to make sure it's our problem, and not godot's
for attempt in 1 2 3; do
	if timeout 600 $GODOT \
		--headless \
		--verbose \
		--path "./fixtures/e2e/Pocket-Godot/" \
		--export-release "ShipThis (Android)" \
		"./output.aab" 2>&1 | tee "$LOG"; then
		if ! grep -qF "# ShipThis build finished. Download it from the ShipThis dashboard." "$LOG"; then
			echo "Export finished without completion marker"
			exit 1
		fi
		break
	fi

	echo "Attempt $attempt/3 failed"
	if [ "$attempt" -eq 3 ]; then
		echo "All attempts exhausted, failing build"
		exit 1
	fi
done
