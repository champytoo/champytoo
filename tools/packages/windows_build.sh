#!/bin/sh
# Make the package for Windows, or a program with the tests, inside the container of
# `windows.Dockerfile`.
#     sh tools/packages/windows_build.sh [tests]
set -e
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^version = "\(.*\)"$/\1/p' champytoo.nimble)
compiler=x86_64-w64-mingw32

compile() { # OPTION... ; the main routine of a program has little room on Windows, unless it asks
  tools/bin/nim c --os:windows --cpu:amd64 --cc:clang --clang.exe:$compiler-clang \
    --clang.linkerexe:$compiler-clang --passL:"-static -Wl,--stack,8388608" "$@"
}

mkdir -p work/release
if [ "$1" = tests ]; then
  { echo '{.push warning[UnusedImport]: off.}'
    grep -l '^## Needs nothing of the original\.$' tests/t*.nim | sed 's|.*/\(.*\)\.nim|import \1|'
  } > work/free_tests.nim
  compile -d:testing -p:tests -o:work/release/free_tests.exe work/free_tests.nim
  exit
fi

sed "s/@VERSION@/$version/; s/@NUMBERS@/$(echo "$version" | tr . ,),0/" tools/packages/windows.rc > work/windows.rc
$compiler-windres -I assets/icon work/windows.rc work/windows.o
name=ChampyToo-$version-windows
folder=work/release/$name
rm -rf "$folder"
mkdir -p "$folder"
compile -d:packaged --app:gui --passL:"$PWD/work/windows.o" -o:"$folder/ChampyToo.exe" src/champytoo.nim
$compiler-strip --strip-debug "$folder/ChampyToo.exe" # the names of routines stay, see `docs/CONTRIBUTING.md`
sh tools/packages/licenses.sh "$folder/Licenses" work/sdl/windows
cp /opt/windows/$compiler/share/mingw32/COPYING.MinGW-w64-runtime.txt "$folder/Licenses/MinGW-w64.txt"
# The editor of Windows wants these ends of lines.
find "$folder/Licenses" -name '*.txt' -exec sed -i 's/\r*$/\r/' {} +
sh tools/packages/look_through.sh "$folder"
(cd work/release && zip -qr9X "$name.zip" "$name")
