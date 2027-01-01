#!/bin/sh
# Make the package for Macs, try it, and add it to the draft of a release, where the workflow
# "Release" puts the packages for the other systems.
#     sh tools/packages/add_mac.sh
#
# Run this on a Mac as soon as the tag is pushed. It waits until the draft is there. On one of Apple's
# own processors it needs Rosetta, to try the half for Intel too.
set -e
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^version = "\(.*\)"$/\1/p' champytoo.nimble)
tag=v$version
if [ "$(git describe --tags --exact-match --dirty 2> /dev/null)" != "$tag" ]; then
  echo "This is not what has the tag $tag, or something was changed since."
  exit 1
fi

name=ChampyToo-$version-macos.dmg
package=work/release/$name
sh tools/packages/macos.sh
sh tools/packages/try.sh "$package"
arch -x86_64 sh tools/packages/try.sh "$package"

run=$(gh run list --workflow release.yml --branch "$tag" --limit 1 --json databaseId --jq '.[].databaseId')
echo "Waiting for the other packages"
if ! gh run watch "$run" --exit-status > /dev/null; then
  echo "The workflow for $tag has failed, so there is no draft."
  exit 1
fi
if [ "$(gh release view "$tag" --json isDraft --jq .isDraft)" != true ]; then
  echo "$tag is public already, so nothing was added to it."
  exit 1
fi
sums=$(mktemp -d)
trap 'rm -rf "$sums"' EXIT
gh release download "$tag" --pattern SHA256SUMS.txt --output "$sums/others.txt"
(grep -vF "$name" "$sums/others.txt"; cd work/release && shasum -a 256 "$name") |
  sort -k 2 > "$sums/SHA256SUMS.txt"
gh release upload "$tag" --clobber "$package" "$sums/SHA256SUMS.txt"
echo "The draft of $tag has all packages now"
