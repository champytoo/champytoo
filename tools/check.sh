#!/bin/sh
# Every check, at the same time: style and names, the original without a window, and the app itself.
#     sh tools/check.sh
cd "$(dirname "$0")/.."
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
run() { name=$1; shift; "$@" > "$results/$name.txt" 2>&1 || touch "$results/$name.failed"; }
run style fennel --add-fennel-path 'port/?.fnl' tools/style.fnl port/app/*.fnl port/host/*.fnl \
    port/io/*.fnl port/mode/*.fnl port/sim/*.fnl port/ui/*.fnl port/test/*.fnl \
    tools/style.fnl &
run keywords fennel --add-fennel-path 'port/?.fnl' tools/keywords.fnl port/app/*.fnl \
    port/host/*.fnl port/io/*.fnl port/mode/*.fnl port/sim/*.fnl port/ui/*.fnl -- port/test/*.fnl &
run host luajit port/test/run.lua host &
run names luajit port/test/run.lua names &
run sorting luajit port/test/run.lua sorting &
run files luajit port/test/run.lua files &
run saving luajit port/test/run.lua saving &
run saved-game luajit port/test/run.lua saved-game &
run match luajit port/test/run.lua match &
run history luajit port/test/run.lua history &
run name-choice luajit port/test/run.lua name-choice &
run controller luajit port/test/run.lua controller &
run printing luajit port/test/run.lua printing &
run team-choice luajit port/test/run.lua team-choice &
run squad luajit port/test/run.lua squad &
run squad-teams luajit port/test/run.lua squad teams &
run tactics luajit port/test/run.lua tactics &
run tactics-match luajit port/test/run.lua tactics match &
run tactics-teams luajit port/test/run.lua tactics teams &
run transfers luajit port/test/run.lua transfers &
run search-finds luajit port/test/run.lua search finds &
run search-orders luajit port/test/run.lua search orders &
run search-words luajit port/test/run.lua search words &
run search-others luajit port/test/run.lua search others &
run ratings luajit port/test/run.lua selection ratings in-match &
run foreigners luajit port/test/run.lua selection foreigners match-day &
run teams luajit port/test/run.lua selection teams season/1997-11 &
run teams-match luajit port/test/run.lua selection match in-match &
run drawing luajit port/test/run.lua drawing &
run autosave luajit port/test/run.lua autosave &
run app tools/bin/love port --check &
wait
all="style keywords host files names sorting saving saved-game match history name-choice controller autosave
printing drawing team-choice squad squad-teams tactics tactics-match
tactics-teams transfers search-finds search-orders search-words search-others
ratings foreigners teams teams-match app"
for name in $all; do
  [ -e "$results/$name.failed" ] && echo "FAILED: $name" && cat "$results/$name.txt"
done
[ -z "$(ls "$results" | grep failed)" ] && echo "ok:" $all
