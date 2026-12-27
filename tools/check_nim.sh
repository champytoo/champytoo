#!/bin/sh
# Every check of the Nim version: its tests, all at the same time, the app and the length of lines.
#     sh tools/check_nim.sh
cd "$(dirname "$0")/.."
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
for test in tests/t*.nim; do
  name=$(basename "$test" .nim)
  tools/bin/nim c -r "$test" > "$results/$name.txt" 2>&1 || touch "$results/$name.failed" &
done
tools/bin/nim c src/championship_manager.nim > "$results/app.txt" 2>&1 || touch "$results/app.failed" &
wait
awk 'length > 100 { print FILENAME ":" FNR ": longer than 100"; bad = 1 } END { exit bad }' \
    $(find src tests -name '*.nim') > "$results/lines.txt" || touch "$results/lines.failed"
for failed in "$results"/*.failed; do
  [ -e "$failed" ] || { echo "ok: $(ls "$results" | sed 's/\.txt//' | tr '\n' ' ')"; exit 0; }
  echo "FAILED: $(basename "$failed" .failed)"
  cat "${failed%.failed}.txt"
done
exit 1
