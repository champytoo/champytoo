#!/bin/sh
# Put what ChampyToo needs into work/, and nothing anywhere else: the Unicorn library from Python's
# `unicorn` package, the Nim compiler and the libraries that are written in Nim. The first is only for
# tests that run the original, and is left out if Python does not have it.
#     pip3 install --user unicorn && sh tools/setup.sh
set -e
cd "$(dirname "$0")/.."

mkdir -p work/lib
library=libunicorn.so.2 # `tests/host/processor.nim` knows these names too
if [ "$(uname -s)" = Darwin ]; then library=libunicorn.2.dylib; fi
if folder=$(python3 -c 'import pathlib, unicorn; print(pathlib.Path(unicorn.__file__).parent / "lib")' \
    2> /dev/null) && [ -e "$folder/$library" ]; then
  cp "$folder/$library" work/lib/
  echo "work/lib/$library is in place"
else echo "without unicorn: no test can run the original"; fi

# Other systems use the Nim that is installed there, 2.2 or newer; see tools/bin/nim.
case "$(uname -sm)" in
  "Darwin arm64") system=macosx_arm64
    checksum=1bba86ffb6720197c18c28d9da0e080e91e2654b26e4242ec53a6fd975a17f85 ;;
  "Linux x86_64") system=linux_x64
    checksum=d732d697548c833af6b1da290c6372ad63974406d61011b1545263d41f9b3e00 ;;
  "Linux aarch64") system=linux_arm64
    checksum=a39d9cff42e08197cd7ba9b8af83d89a872ed82aa4ebe8cbc445ffc09b005c5e ;;
esac
if [ -n "$system" ] && [ ! -x work/nim/bin/nim ]; then
  release=2026-12-23-version-2-4-1faa1d2565597857ddda8dcd735fc20b66b20899
  archive=work/nim.tar.xz
  curl -fL -o "$archive" \
    "https://github.com/nim-lang/nightlies/releases/download/$release/nim-2.4.5-$system.tar.xz"
  echo "$checksum  $archive" | shasum -a 256 -c -
  mkdir -p work/nim
  tar xf "$archive" -C work/nim --strip-components 1
  rm "$archive"
  echo "work/nim is in place"
fi

# The number of a commit stands for exactly what is in it.
fetch_package() { # NAME REPOSITORY COMMIT
  package=work/packages/$1
  if [ "$(git -C "$package" rev-parse -q --verify HEAD 2>/dev/null)" != "$3" ] || [ ! -d "$package/.git" ]; then
    mkdir -p "$package"
    git -C "$package" init -q
    git -C "$package" fetch -q --depth 1 "$2" "$3"
    git -C "$package" checkout -q -f FETCH_HEAD
  fi
  echo "$package is in place"
}
fetch_package sdl3 https://github.com/nim-lang/sdl3 32112b94786a0130e9726a099696eaeaa35bc11e
fetch_package zippy https://github.com/guzba/zippy d04ef53d76132bbd46e4a4a9058440831f0b4824
fetch_package ogg https://github.com/xiph/ogg be05b13e98b048f0b5a0f5fa8ce514d56db5f822 # v1.3.6
fetch_package vorbis https://github.com/xiph/vorbis 0657aee69dec8508a0011f47f3b69d7538e9d262 # v1.3.7
