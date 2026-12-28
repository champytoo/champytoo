#!/bin/sh
# Every check: the app, the tests, some at the same time, copies of the whole game, texts that may be
# gone before they are used, routines that nobody uses, and the length of routines, modules and lines.
# One program has all tests, as compiling them one by one takes many times longer.
#     sh tools/check.sh [HOW-MANY-AT-A-TIME]
#
# Tests with the line `## Needs nothing of the original.` have a program of their own, which finds
# neither the game nor the emulator. Without a copy of the game only these are run, and the others
# are only looked through by the compiler.
cd "$(dirname "$0")/.."
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
export results
at_a_time=${1:-8}
all=$(ls tests/t*.nim)
free=$(grep -l '^## Needs nothing of the original\.$' $all)
others=$(grep -L '^## Needs nothing of the original\.$' $all)

compile() {
  tools/bin/nim "$@" > "$results/$name.txt" 2>&1 || touch "$results/$name.failed"
}
join() { # TEST...
  echo '{.push warning[UnusedImport]: off.}'
  for test in "$@"; do echo "import $(basename "$test" .nim)"; done
}
run() { # PROGRAM TEST...
  export program=$1
  shift
  printf '%s\n' "$@" | xargs -P "$at_a_time" -n 1 sh -c '
    result=$results/$(basename "$1" .nim)
    sed -n "s/^suite \"\(.*\)\":$/\1::/p" "$1" | tr "\n" "\0" | xargs -0 "$program" \
        > "$result.txt" 2>&1 || touch "$result.failed"
    grep -q "\[OK\]\|\[SKIPPED\]" "$result.txt" || touch "$result.failed"' check ||
    touch "$results/run.failed"
}

ls "${CM9798:-cm9798-official}" 2> /dev/null | grep -qi '^cm2e16\.exe$' && has_original=yes
mkdir -p work
join $all > work/all_tests.nim
join $free > work/free_tests.nim
name=app compile c src/championship_manager.nim &
name=free_tests compile c -p:tests work/free_tests.nim &
name=all_tests compile $([ -n "$has_original" ] && echo c || echo check) -p:tests work/all_tests.nim
wait
if [ ! -e "$results/free_tests.failed" ]; then
  (export CM9798="$results/no-game"; run work/bin/free_tests $free)
  if grep -q libunicorn work/bin/free_tests; then
    echo "one of these needs the emulator:" $free > "$results/free_tests.txt"
    touch "$results/free_tests.failed"
  fi
fi
if [ -z "$has_original" ]; then
  [ -e "$results/free_tests.failed" ] || for tool in copies lent; do
    python3 tools/$tool.py free_tests > "$results/$tool.txt" 2>&1 || touch "$results/$tool.failed"
  done
elif [ ! -e "$results/all_tests.failed" ]; then
  run work/bin/all_tests $others
  for tool in copies lent; do
    python3 tools/$tool.py > "$results/$tool.txt" 2>&1 || touch "$results/$tool.failed"
  done
  [ -e "$results/app.failed" ] || python3 tools/unused.py > "$results/unused.txt" 2>&1 ||
    touch "$results/unused.failed"
fi
python3 tools/lengths.py > "$results/lengths.txt" 2>&1 || touch "$results/lengths.failed"
awk 'length > 100 { print FILENAME ":" FNR ": longer than 100"; bad = 1 } END { exit bad }' \
    $(find src tests -name '*.nim') > "$results/lines.txt" || touch "$results/lines.failed"
sed -n 's/^suite "\(.*\)":$/\1/p' $all | sort | uniq -d | sed 's/$/: the name of two suites/' \
    > "$results/suites.txt"
[ ! -s "$results/suites.txt" ] || touch "$results/suites.failed"
for failed in "$results"/*.failed; do
  [ -e "$failed" ] || {
    echo "ok: $(ls "$results" | sed 's/\.txt//' | tr '\n' ' ')"
    [ -n "$has_original" ] || echo "not run without the original: $(echo $others | wc -w | tr -d " ") files of tests"
    exit 0
  }
  echo "FAILED: $(basename "$failed" .failed)"
  cat "${failed%.failed}.txt" 2> /dev/null
done
exit 1
