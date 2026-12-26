#!/bin/sh
# Build LÖVE 12 from the commit in tools/love/revision, the one ../decomp uses too, to work/love.
# LÖVE 12 has no release yet, and its CMake build for macOS is unofficial: the patch adds what the
# Xcode build has. Needs Apple's command-line tools on an Apple chip, and:
#     brew install cmake ninja sdl3 freetype harfbuzz libmodplug theora libogg libvorbis \
#       openal-soft luajit
# LOVE_BUILD_JOBS limits how many files it compiles at a time.
set -eu
cd "$(dirname "$0")/.."
if [ "$(uname -sm)" != "Darwin arm64" ]; then
  echo "This build is only for macOS on an Apple chip." >&2
  exit 1
fi
revision=$(cat tools/love/revision)
work="$PWD/work/love"
archive="$work/love-$revision.tar.gz"
brew=$(brew --prefix)

mkdir -p "$work"
if [ ! -f "$archive" ]; then
  curl --fail --location --silent --show-error --retry 3 --output "$archive.part" \
    "https://codeload.github.com/love2d/love/tar.gz/$revision"
  mv "$archive.part" "$archive"
fi
rm -rf "$work/source"
mkdir "$work/source"
tar -xzf "$archive" --strip-components=1 -C "$work/source"
patch --batch --forward -d "$work/source" -p1 < tools/love/macos-cmake.patch

cmake -S "$work/source" -B "$work/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_OSX_ARCHITECTURES=arm64 \
  -DCMAKE_PREFIX_PATH="$brew;$brew/opt/openal-soft;$brew/opt/luajit" \
  -DCMAKE_RUNTIME_OUTPUT_DIRECTORY="$work/install/bin" \
  -DCMAKE_LIBRARY_OUTPUT_DIRECTORY="$work/install/lib" \
  '-DCMAKE_BUILD_RPATH=@loader_path/../lib' \
  -DLOVE_JIT=ON \
  -DLUAJIT_INCLUDE_DIR="$brew/opt/luajit/include/luajit-2.1" \
  -DLUAJIT_LIBRARY="$brew/opt/luajit/lib/libluajit-5.1.dylib" \
  -DOPENAL_INCLUDE_DIR="$brew/opt/openal-soft/include/AL" \
  -DOPENAL_LIBRARY="$brew/opt/openal-soft/lib/libopenal.dylib"
cmake --build "$work/build" --target love --parallel "${LOVE_BUILD_JOBS:-$(sysctl -n hw.logicalcpu)}"
tools/bin/love --version
