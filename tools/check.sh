#!/bin/sh
# Every check: the app, the tests, some at the same time, copies of the whole game, texts that may be
# gone before they are used, routines that nobody uses, and the length of routines, modules and lines,
# whether all is formatted, and whether `docs/FIXES.md` counts its entries right.
# One program has all tests, as compiling them one by one takes many times longer.
#     sh tools/check.sh [HOW-MANY-AT-A-TIME]
#
# Tests with the line `## Needs nothing of the original.` have a program of their own, which finds
# neither the game nor the emulator. Without a copy of the game only these are run, and the others
# are only looked through by the compiler.
#
# A test skips itself when it needs a recorded season or a graphics card that is not there. The end
# of the output names those tests, so that nobody believes that they have passed.
#
# The files that took longest the last time begin first, so that nobody waits for a long one in the
# end. `work/test_times.txt` remembers how long that was.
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
longest_first() { # TEST... ; a file that is not known yet comes first
  printf '%s\n' "$@" | awk '
    BEGIN { while ((getline line < "work/test_times.txt") > 0) { split(line, a, " "); time[a[2]] = a[1] } }
    { print ($1 in time ? time[$1] : 9999), $1 }' |
    sort -rn | cut -d' ' -f2
}
run() { # TEST... ; those that are free with the program that finds nothing of the original
  longest_first "$@" | xargs -P "$at_a_time" -n 1 sh -c '
    result=$results/$(basename "$1" .nim)
    program=work/bin/all_tests
    if grep -q "^## Needs nothing of the original\.$" "$1"; then
      program=work/bin/free_tests
      export CM9798="$results/no-game"
    fi
    begun=$(date +%s)
    sed -n "s/^suite \"\(.*\)\":$/\1::/p" "$1" | tr "\n" "\0" | xargs -0 "$program" \
        > "$result.txt" 2>&1 || touch "$result.failed"
    grep -q "\[OK\]\|\[SKIPPED\]" "$result.txt" || touch "$result.failed"
    echo "$(($(date +%s) - begun)) $1" >> "$results/.times"' check ||
    touch "$results/run.failed"
  sort -rn "$results/.times" > work/test_times.txt
}
look() { # TOOL [ARGUMENT...]
  python3 "tools/$1.py" $2 > "$results/$1.txt" 2>&1 || touch "$results/$1.failed"
}

ls "${CM9798:-cm9798-official}" 2> /dev/null | grep -qi '^cm2e16\.exe$' && has_original=yes
mkdir -p work
join $all > work/all_tests.nim
join $free > work/free_tests.nim
name=app compile c src/champytoo.nim &
name=free_tests compile c -p:tests work/free_tests.nim &
name=all_tests compile $([ -n "$has_original" ] && echo c || echo check) -p:tests work/all_tests.nim
wait
if [ ! -e "$results/free_tests.failed" ] && grep -q libunicorn work/bin/free_tests; then
  echo "one of these needs the emulator:" $free > "$results/free_tests.txt"
  touch "$results/free_tests.failed"
fi
if [ -e "$results/free_tests.failed" ] || [ -e "$results/all_tests.failed" ]; then
  echo "no tests were run" > "$results/run.txt"
  touch "$results/run.failed"
elif [ -n "$has_original" ]; then
  [ -e "$results/app.failed" ] || look unused &
  look copies &
  look lent &
  run $all
else
  look copies free_tests &
  look lent free_tests &
  run $free
fi
wait
look lengths &
look unmarked &
look format --check
wait
awk 'length > 100 { print FILENAME ":" FNR ": longer than 100"; bad = 1 } END { exit bad }' \
    $(find src tests -name '*.nim') > "$results/lines.txt" || touch "$results/lines.failed"
sed -n 's/^suite "\(.*\)":$/\1/p' $all | sort | uniq -d | sed 's/$/: the name of two suites/' \
    > "$results/suites.txt"
[ ! -s "$results/suites.txt" ] || touch "$results/suites.failed"
grep -H '\[SKIPPED\]' "$results"/t*.txt 2> /dev/null | sed "s|.*/\(t[a-z]*\)\.txt:|skipped, as something is missing: \1:|"
fixes=$(sed '1,/^## /d' docs/FIXES.md | grep -c '^- ●')
grep -q "^\*\*$fixes issues " docs/FIXES.md || {
  echo "docs/FIXES.md lists $fixes issues, but its first line has another number" > "$results/fixes.txt"
  touch "$results/fixes.failed"
}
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
