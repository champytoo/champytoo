#!/bin/sh
# Look through what goes into a package: it must have nothing of the original game, and nothing about
# the computer that it was made on. Prints everything that is in it.
#     sh tools/packages/look_through.sh FOLDER
set -e
cd "$(dirname "$0")/../.."
bad=$(mktemp)
trap 'rm -f "$bad"' EXIT
find "$1" -type f | grep -iE '\.(db1|pcx|fnt|bin|sav|save|s8|s16|raw|pcm|wav|fli|ttf|fon)$' >> "$bad" || true
# Folders of this computer, of those at GitHub, and of the containers.
for folder in "$PWD" "$HOME/" /Users/ /home/ /build/ /tmp/ /private/ /opt/homebrew /Library/Developer; do
  grep -roaE -- "$folder[[:print:]]{0,60}" "$1" | sort -u | head -5 >> "$bad" || true
done
(cd "$1" && find . -type f -exec ls -l {} + | awk '{ print $5, $9 }' | sort -k 2)
if [ -s "$bad" ]; then
  echo "This must not be in a package:"
  cat "$bad"
  exit 1
fi
