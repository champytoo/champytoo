#!/bin/sh
# Build SDL out of its source as a library that becomes a part of the program, so that players have
# nothing to install. It knows how to show windows and play sound in several ways, and looks for
# what the computer has when the program runs.
#     sh tools/packages/build_sdl.sh FOLDER [OPTION-OF-CMAKE...]
set -e
version=3.4.22
checksum=60311d7eb782ba4db8dcf29c01c25e04071973a464a31dd96016dcdbe3ec9427

mkdir -p "$1"
folder=$(cd "$1" && pwd)
shift
if [ -e "$folder/lib/pkgconfig/sdl3.pc" ] && [ "$(cat "$folder/built")" = "$version $*" ]; then
  echo "$folder is in place"
  exit 0
fi
rm -rf "$folder/source" "$folder/build" "$folder/java"
mkdir -p "$folder/source"
curl -fsSL -o "$folder/source.tar.gz" \
  "https://github.com/libsdl-org/SDL/releases/download/release-$version/SDL3-$version.tar.gz"
echo "$checksum  $folder/source.tar.gz" | shasum -a 256 -c -
tar xf "$folder/source.tar.gz" -C "$folder/source" --strip-components 1

# The names of the source files get into the program, and nobody needs to know where they were.
cmake -S "$folder/source" -B "$folder/build" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$folder" -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_C_FLAGS="-ffile-prefix-map=$folder/source=sdl" \
  -DCMAKE_OBJC_FLAGS="-ffile-prefix-map=$folder/source=sdl" \
  -DSDL_SHARED=OFF -DSDL_STATIC=ON -DSDL_TEST_LIBRARY=OFF -DSDL_CAMERA=OFF "$@" \
  > "$folder/build.txt"
cmake --build "$folder/build" --parallel "${JOBS:-3}" >> "$folder/build.txt"
cmake --install "$folder/build" >> "$folder/build.txt"
cp -R "$folder/source/android-project/app/src/main/java" "$folder/java" # for Android only
cp "$folder/source/LICENSE.txt" "$folder/LICENSE.txt"
cp "$folder/source/src/video/yuv2rgb/LICENSE" "$folder/LICENSE-yuv2rgb.txt"
rm -rf "$folder/source" "$folder/build" "$folder/source.tar.gz"
echo "$version $*" > "$folder/built"
echo "$folder is in place"
