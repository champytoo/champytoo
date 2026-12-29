#!/bin/sh
# Put the licenses of everything in the program into a folder: of ChampyToo, its fonts, the libraries
# and Nim's own library. `docs/ASSETS.md` says who made the fonts and the photo.
#     sh tools/packages/licenses.sh FOLDER FOLDER-OF-SDL
set -e
cd "$(dirname "$0")/../.."
mkdir -p "$1/fonts"
cp LICENSE "$1/ChampyToo.txt"
cp LICENSE-EXCEPTION.md "$1/ChampyToo-exception.txt"
cp docs/ASSETS.md "$1/fonts-and-photo.txt"
cp assets/fonts/*.txt "$1/fonts/"
cp "$2/LICENSE.txt" "$1/SDL.txt"
cp "$2/LICENSE-yuv2rgb.txt" "$1/SDL-yuv2rgb.txt"
cp work/packages/sdl3/LICENSE.md "$1/SDL-for-Nim.txt"
cp work/packages/zippy/LICENSE "$1/zippy.txt"
cp work/packages/ogg/COPYING "$1/Ogg.txt"
cp work/packages/vorbis/COPYING "$1/Vorbis.txt"
if [ -e work/nim/copying.txt ]; then cp work/nim/copying.txt "$1/Nim.txt"
else cp "$NIM_LICENSE" "$1/Nim.txt"; fi
cat > "$1/README.txt" <<END
ChampyToo is free software under the GNU General Public License, version 3 or any later version.
Its source: https://github.com/champytoo/champytoo

The other files in this folder are the licenses of what is built into the program.
END
