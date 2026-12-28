#!/bin/sh
# Every check: the app, the tests, some at the same time, copies of the whole game, routines that
# nobody uses, and the length of lines. One program has all tests, as compiling them one by one takes
# many times longer.
#     sh tools/check.sh [HOW-MANY-AT-A-TIME]
cd "$(dirname "$0")/.."
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
export results
compile() {
  tools/bin/nim c "$@" > "$results/$name.txt" 2>&1 || touch "$results/$name.failed"
}
mkdir -p work
{
  echo '{.push warning[UnusedImport]: off.}'
  for test in tests/t*.nim; do echo "import $(basename "$test" .nim)"; done
} > work/all_tests.nim
name=app compile src/championship_manager.nim &
name=all_tests compile -p:tests work/all_tests.nim
wait
[ -e "$results/all_tests.failed" ] || ls tests/t*.nim | xargs -P "${1:-8}" -n 1 sh -c '
  result=$results/$(basename "$1" .nim)
  sed -n "s/^suite \"\(.*\)\":$/\1::/p" "$1" | tr "\n" "\0" | xargs -0 work/bin/all_tests \
      > "$result.txt" 2>&1 || touch "$result.failed"
  grep -q "\[OK\]\|\[SKIPPED\]" "$result.txt" || touch "$result.failed"' check || touch "$results/run.failed"
[ -e "$results/all_tests.failed" ] || python3 tools/copies.py > "$results/copies.txt" 2>&1 ||
  touch "$results/copies.failed"
[ -e "$results/app.failed" ] || [ -e "$results/all_tests.failed" ] ||
  python3 tools/unused.py > "$results/unused.txt" 2>&1 || touch "$results/unused.failed"
awk 'length > 100 { print FILENAME ":" FNR ": longer than 100"; bad = 1 } END { exit bad }' \
    $(find src tests -name '*.nim') > "$results/lines.txt" || touch "$results/lines.failed"
sed -n 's/^suite "\(.*\)":$/\1/p' tests/t*.nim | sort | uniq -d | sed 's/$/: the name of two suites/' \
    > "$results/suites.txt"
[ ! -s "$results/suites.txt" ] || touch "$results/suites.failed"
for failed in "$results"/*.failed; do
  [ -e "$failed" ] || { echo "ok: $(ls "$results" | sed 's/\.txt//' | tr '\n' ' ')"; exit 0; }
  echo "FAILED: $(basename "$failed" .failed)"
  cat "${failed%.failed}.txt" 2> /dev/null
done
exit 1
