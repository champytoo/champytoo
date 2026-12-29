#!/bin/sh
# Make the package for Android, still without a signature, inside the container of
# `android.Dockerfile`.
#     sh tools/packages/android_build.sh
set -e
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^version = "\(.*\)"$/\1/p' champytoo.nimble)
number=$(echo "$version" | awk -F. '{ print $1 * 10000 + $2 * 100 + $3 }') # each release needs a higher one
oldest=26 # Android 8
newest=36 # what the program was made for
compiler=aarch64-linux-android$oldest-clang
folder=work/android/package
rm -rf work/android
mkdir -p "$folder/lib/arm64-v8a" "$folder/assets" work/android/java \
  work/android/res/mipmap-anydpi work/android/res/drawable-nodpi work/release

tools/bin/nim c --os:android --cpu:arm64 --cc:clang --clang.exe:$compiler --clang.linkerexe:$compiler \
  -d:packaged --app:lib --noMain -o:"$folder/lib/arm64-v8a/libchampytoo.so" src/champytoo.nim
cp work/sdl/android/lib/libSDL3.so "$folder/lib/arm64-v8a/"
llvm-strip --strip-debug "$folder"/lib/arm64-v8a/*.so # the names of routines stay, see `src/app/problems.nim`
sh tools/packages/licenses.sh "$folder/assets/licenses" work/sdl/android

javac -nowarn --release 17 -cp /opt/android/platform/android.jar -d work/android/java \
  $(find work/sdl/android/java -name '*.java') tools/packages/android/*.java
d8 --release --min-api $oldest --lib /opt/android/platform/android.jar --output "$folder" \
  $(find work/android/java -name '*.class')

cp tools/packages/android/icon.xml work/android/res/mipmap-anydpi/
cp assets/icon/champytoo.png work/android/res/drawable-nodpi/ball.png
aapt2 compile --dir work/android/res -o work/android/res.zip
aapt2 link -o work/android/empty.apk -I /opt/android/platform/android.jar -A "$folder/assets" \
  --manifest tools/packages/android/AndroidManifest.xml --min-sdk-version $oldest \
  --target-sdk-version $newest --version-code "$number" --version-name "$version" work/android/res.zip
sh tools/packages/look_through.sh "$folder"

# Android runs the libraries where they are in the package, so they are not compressed.
(cd "$folder" && zip -qX ../empty.apk classes.dex && zip -qX0r ../empty.apk lib)
zipalign -f -P 16 4 work/android/empty.apk "work/release/ChampyToo-$version-android.apk"
