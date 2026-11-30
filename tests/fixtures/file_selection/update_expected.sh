#!/usr/bin/env bash
# Run make_fixtures.py first to write the test projects.
# Writes expected/<platform>.txt (the files the CLI picks, sorted) and
# expected/<platform>.warnings.txt for each fixture, using `shipthis game ship --dryRun`.
#
# Needs the shipthis CLI, logged in, and the ID of any game on that account:
#   SHIPTHIS_GAME_ID=<id> ./update_expected.sh
# Nothing is uploaded or built.
set -euo pipefail
cd "$(dirname "$0")"
: "${SHIPTHIS_GAME_ID:?set SHIPTHIS_GAME_ID}"
for dir in */; do
  name="${dir%/}"
  mkdir -p "$name/expected"
  for platform in android ios; do
    out="$(cd "$name/project" && shipthis game ship --dryRun --platform "$platform" --useDemoCredentials \
      --gameEngineVersion 4.5 --gameId "$SHIPTHIS_GAME_ID" 2>&1 | sed $'s/\x1b\\[[0-9;]*[A-Za-z]//g' | grep -v '^$')"
    printf '%s\n' "$out" | sed -n '/^Dry run - would ship/,$p' | tail -n +2 | sed 's/^  //' | LC_ALL=C sort \
      > "$name/expected/$platform.txt"
    printf '%s\n' "$out" | grep -E 'legacy|No file globs|upgrade|out of date' > "$name/expected/$platform.warnings.txt" || true
    echo "$name $platform: $(wc -l < "$name/expected/$platform.txt") files"
  done
done
