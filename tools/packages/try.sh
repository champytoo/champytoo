#!/bin/sh
# Start a finished package without a window and without sound, and see whether it still runs after
# ten seconds.
#     sh tools/packages/try.sh PACKAGE
#
# When ChampyToo cannot go on it writes a report, and may then wait with a message. So a report counts
# as a failure too. On Macs and Linux the trial has a home folder of its own, and never touches the
# games of whoever starts it. On Windows it uses the player's own folder.
set -e
tar=tar
if [ -n "$SYSTEMROOT" ]; then # Windows has no unzip, but its own tar takes a .zip file
  tar=$(cygpath "$SYSTEMROOT")/System32/tar.exe
fi
home=$(mktemp -d)
image=$home/image
clean() {
  if [ -d "$image/ChampyToo.app" ]; then hdiutil detach -quiet -force "$image"; fi
  rm -rf "$home" || true # Windows may still hold the program for a moment
}
trap clean EXIT

case $1 in
  *.dmg)
    mkdir "$image"
    hdiutil attach -quiet -nobrowse -readonly -mountpoint "$image" "$1"
    program=$image/ChampyToo.app/Contents/MacOS/ChampyToo
    kept="$home/Library/Application Support/champytoo" ;;
  *.AppImage)
    program=$home/champytoo
    cp "$1" "$program"
    chmod +x "$program"
    kept=$home/.local/share/champytoo ;;
  *.zip)
    "$tar" -xf "$1" -C "$home"
    program=$(echo "$home"/*/ChampyToo.exe)
    kept=$(cygpath "$APPDATA")/champytoo ;;
  *) echo "no package that can be tried here: $1"; exit 1 ;;
esac

export HOME="$home" CFFIXED_USER_HOME="$home" # Macs want the second one
unset XDG_DATA_HOME
export SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy
export APPIMAGE_EXTRACT_AND_RUN=1 # as a container cannot open an AppImage in the usual way
touch "$home/begun"
"$program" > "$home/said.txt" 2>&1 &
process=$!
sleep 10
if ! kill -0 $process 2> /dev/null; then failure=" It has ended by itself."; fi
if [ ! -d "$kept" ]; then failure="$failure It has not made its folder $kept."
else
  reports=$(find "$kept" -name 'problem*' -newer "$home/begun")
  if [ -n "$reports" ]; then failure="$failure It has written a report."; fi
fi
kill $process 2> /dev/null || true
wait $process 2> /dev/null || true
if [ -n "$failure" ]; then
  echo "$1 does not run.$failure"
  cat "$home/said.txt"
  echo "$reports" | while read -r report; do
    case $report in
      *.txt) cat "$report" ;;
      *.zip) "$tar" -xOf "$report" '*.txt' || true ;;
    esac
  done
  exit 1
fi
echo "$1 runs"
