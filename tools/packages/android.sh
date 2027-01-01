#!/bin/sh
# Make the package for Android with Docker, for 64-bit ARM processors.
#     sh tools/packages/android.sh
#
# Android only takes a newer version of a program that has the signature of the older one. The key
# for it is `work/android-key/key`, or in the folder that ANDROID_KEY names, and the password is
# beside it. The first time a key is made. Nobody can replace it: keep a copy of the one for
# releases.
set -e
cd "$(dirname "$0")/../.."
folder=${ANDROID_KEY:-work/android-key}
if [ ! -e "$folder/key" ]; then
  image=champytoo-android # It is large and takes long to store, so only for this.
  docker build --platform linux/amd64 --target tools -t $image -f tools/packages/android.Dockerfile .
  (umask 077 && mkdir -p "$folder" && openssl rand -hex 16 > "$folder/password")
  docker run --rm --platform linux/amd64 -v "$(cd "$folder" && pwd):/key" $image \
    keytool -genkeypair -keystore /key/key -storepass:file /key/password -alias champytoo \
    -keyalg RSA -keysize 4096 -validity 20000 -dname CN=ChampyToo
fi
docker build --platform linux/amd64 -f tools/packages/android.Dockerfile --output work/release \
  --build-arg "CHAMPYTOO_BUILD=$(sh tools/packages/name_build.sh)" \
  --secret "id=key,src=$folder/key" --secret "id=password,src=$folder/password" .
ls -l work/release/*.apk
