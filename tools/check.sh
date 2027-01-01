#!/bin/sh
# Every check, to run before a change comes in:
#
#     sh tools/check.sh [HOW-MANY-TESTS-AT-A-TIME]
#
# It compiles the app, also for other systems, and the tools, runs the tests, and looks at the code with
# the scripts in `tools/checks/`. Each of these says at its top what it looks for. Here are only the short
# checks: no line is too long, no two suites have the same name, and `docs/FIXES.md` counts its entries
# right.
#
# One program has all tests, as compiling them one by one takes many times longer.
#
# The tests in `tests/alone/` have a program of their own, which finds neither the game nor the
# emulator. Without a copy of the game only these are run, and the compiler only looks through those
# in `tests/beside/`.
#
# To run only the tests that need no original, and leave out all else:
#
#     sh tools/check.sh --free-tests [HOW-MANY-TESTS-AT-A-TIME]
#
# A test skips itself when it needs a recorded season or a graphics card that is not there. The end
# of the output names those tests, so that nobody believes that they have passed.
cd "$(dirname "$0")/.."
if [ "$1" = --free-tests ]; then
  only_free_tests=yes
  shift
fi
at_a_time=${1:-8}
free=$(ls tests/alone/t*.nim)
others=$(ls tests/beside/t*.nim)
all="$free $others"

compile() {
  tools/bin/nim "$@" > "$results/$name.txt" 2>&1 || touch "$results/$name.failed"
}
join() { # TEST...
  echo '{.push warning[UnusedImport]: off.}'
  printf '%s\n' "$@" | sed 's|^tests/\(.*\)\.nim$|import \1|'
}
look() { # TOOL [ARGUMENT...]
  python3 "tools/checks/$1.py" $2 > "$results/$1.txt" 2>&1 || touch "$results/$1.failed"
}

ls "${CM9798:-cm9798}" 2> /dev/null | grep -qi '^cm2e16\.exe$' && has_original=yes
mkdir -p work
join $all > work/all_tests.nim
join $free > work/free_tests.nim
if [ -n "$only_free_tests" ]; then
  tools/bin/nim c -d:testing -p:tests work/free_tests.nim &&
    python3 tools/checks/suites.py "$at_a_time" work/bin/free_tests
  exit
fi
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
begun=$(date +%s)
name=app compile c src/champytoo.nim &
# The compiler can look through the program for another system, without the tools of that one.
for system in windows android; do name=$system compile check --os:$system src/champytoo.nim & done
for tool in tools/*.nim; do name=$(basename "$tool" .nim) compile check "$tool" & done
name=free_tests compile c -d:testing -p:tests work/free_tests.nim &
name=all_tests compile $([ -n "$has_original" ] && echo c || echo check) -d:testing -p:tests work/all_tests.nim
wait
echo "compiled in $(($(date +%s) - begun)) seconds"
if [ ! -e "$results/free_tests.failed" ] && grep -q libunicorn work/bin/free_tests; then
  echo "one of these needs the emulator:" $free > "$results/free_tests.txt"
  touch "$results/free_tests.failed"
fi
if [ -e "$results/free_tests.failed" ] || [ -e "$results/all_tests.failed" ]; then
  echo "no tests were run" > "$results/suites.txt"
  touch "$results/suites.failed"
elif [ -n "$has_original" ]; then
  [ -e "$results/app.failed" ] || look unused &
  look copies &
  look lent &
  look suites "$at_a_time work/bin/free_tests work/bin/all_tests"
else
  look copies free_tests &
  look lent free_tests &
  look suites "$at_a_time work/bin/free_tests"
fi
wait
look lengths &
look unmarked &
look format --check
wait
awk 'length > 100 { print FILENAME ":" FNR ": longer than 100"; bad = 1 } END { exit bad }' \
    $(find src tests tools -name '*.nim') > "$results/lines.txt" || touch "$results/lines.failed"
sed -n 's/^suite "\(.*\)":$/\1/p' $all | sort | uniq -d | sed 's/$/: the name of two suites/' \
    > "$results/names.txt"
[ ! -s "$results/names.txt" ] || touch "$results/names.failed"
grep '^skipped' "$results/suites.txt"
tail -1 "$results/suites.txt"
fixes=$(grep -c '^- ●.* \*\*' docs/FIXES.md) # each has a title, unlike what tells about the dots
grep -q "^\*\*$fixes issues " docs/FIXES.md || {
  echo "docs/FIXES.md lists $fixes issues, but says another number" > "$results/fixes.txt"
  touch "$results/fixes.failed"
}
for failed in "$results"/*.failed; do
  [ -e "$failed" ] || {
    echo "ok: $(ls "$results" | sed 's/\..*//' | uniq | tr '\n' ' ')"
    [ -n "$has_original" ] || echo "not run without the original: $(echo $others | wc -w | tr -d " ") files of tests"
    exit 0
  }
  echo "FAILED: $(basename "$failed" .failed)"
  cat "${failed%.failed}.txt" 2> /dev/null
done
exit 1
