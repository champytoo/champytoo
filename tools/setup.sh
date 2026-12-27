#!/bin/sh
# Put what the port needs into work/, and nothing anywhere else: the Unicorn library from Python's
# `unicorn` package, and the Nim compiler.
#     pip3 install --user unicorn && sh tools/setup.sh
set -e
cd "$(dirname "$0")/.."

mkdir -p work/lib
folder=$(python3 -c 'import pathlib, unicorn; print(pathlib.Path(unicorn.__file__).parent / "lib")')
cp "$folder"/libunicorn.2.dylib work/lib/
echo "work/lib/libunicorn.2.dylib is in place"

# Other systems use the Nim that is installed there, 2.2 or newer; see tools/bin/nim.
if [ "$(uname -sm)" = "Darwin arm64" ] && [ ! -x work/nim/bin/nim ]; then
  release=2026-12-23-version-2-4-1faa1d2565597857ddda8dcd735fc20b66b20899
  checksum=1bba86ffb6720197c18c28d9da0e080e91e2654b26e4242ec53a6fd975a17f85
  archive=work/nim.tar.xz
  curl -fL -o "$archive" \
    "https://github.com/nim-lang/nightlies/releases/download/$release/nim-2.4.5-macosx_arm64.tar.xz"
  echo "$checksum  $archive" | shasum -a 256 -c -
  mkdir -p work/nim
  tar xf "$archive" -C work/nim --strip-components 1
  rm "$archive"
  echo "work/nim is in place"
fi
