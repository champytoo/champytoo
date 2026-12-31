#!/bin/sh
# Build the game and play it, from whatever folder this is called. It says first which commit it is,
# as there can be several copies of the repository with different branches.
cd -- "$(dirname -- "$0")/.." || exit 1
git --no-pager log -1 --format='ChampyToo at %h: %s'
exec tools/bin/nim c -r src/champytoo.nim "$@"
