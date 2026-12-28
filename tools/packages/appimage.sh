#!/bin/sh
# Make the AppImage, inside the container of `linux.Dockerfile`.
#     sh tools/packages/appimage.sh
set -e
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^version = "\(.*\)"$/\1/p' champytoo.nimble)
id=io.github.champytoo.champytoo
arch=$(uname -m)
# What an AppImage begins with: a small program that opens the rest. It needs nothing installed.
runtime=https://github.com/AppImage/type2-runtime/releases/download/20251108/runtime-$arch
case $arch in
  x86_64) checksum=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
  aarch64) checksum=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
esac

mkdir -p work/release
tools/bin/nim c -d:packaged -o:work/release/champytoo src/champytoo.nim
folder=work/release/linux
rm -rf "$folder"
sh tools/packages/install_linux.sh "$PWD/work/release/champytoo" "$folder/usr"
sh tools/packages/licenses.sh "$folder/usr/share/licenses/champytoo" work/sdl/linux
cat >> "$folder/usr/share/licenses/champytoo/README.txt" <<END

The part that opens this file is the runtime of AppImage, under the MIT license, with libfuse (LGPL),
squashfuse, zstd, zlib, mimalloc and musl: https://github.com/AppImage/type2-runtime
END
ln -s usr/bin/champytoo "$folder/AppRun"
ln -s usr/share/applications/$id.desktop "$folder/$id.desktop"
ln -s usr/share/icons/hicolor/512x512/apps/$id.png "$folder/$id.png"
ln -s $id.png "$folder/.DirIcon"
sh tools/packages/look_through.sh "$folder"

curl -fsSL -o work/runtime "$runtime"
echo "$checksum  work/runtime" | shasum -a 256 -c -
mksquashfs "$folder" work/files.squashfs -root-owned -noappend -comp zstd -no-progress -quiet
image=work/release/ChampyToo-$version-linux-$arch.AppImage
cat work/runtime work/files.squashfs > "$image"
chmod +x "$image"
