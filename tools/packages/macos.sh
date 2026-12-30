#!/bin/sh
# Make the package for Macs, on a Mac: ChampyToo.app for both kinds of processor, on a disk image.
#     sh tools/packages/macos.sh
#
# It is signed for this computer only ("ad hoc"), unless SIGN_AS names a certificate "Developer ID
# Application". `docs/CONTRIBUTING.md` says what players see, and what is needed for more.
set -e
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^version = "\(.*\)"$/\1/p' champytoo.nimble)
export MACOSX_DEPLOYMENT_TARGET=11.0 # the first one for Apple's own processors

sh tools/setup.sh
sh tools/packages/build_sdl.sh work/sdl/macos "-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64"
export PKG_CONFIG_LIBDIR="$PWD/work/sdl/macos/lib/pkgconfig"

package=work/release/macos
app=$package/ChampyToo.app
rm -rf "$package"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
for processor in arm64 amd64; do
  arch=$([ $processor = amd64 ] && echo x86_64 || echo arm64)
  tools/bin/nim c -d:packaged --cpu:$processor --passC:"-arch $arch" --passL:"-arch $arch" \
    --nimcache:"work/nimcache/macos-$processor" -o:"work/release/champytoo-$arch" src/champytoo.nim
done
lipo -create -output "$app/Contents/MacOS/ChampyToo" work/release/champytoo-arm64 work/release/champytoo-x86_64
rm work/release/champytoo-arm64 work/release/champytoo-x86_64
sed "s/@VERSION@/$version/" tools/packages/Info.plist > "$app/Contents/Info.plist"
cp assets/icon/champytoo.icns "$app/Contents/Resources/"
sh tools/packages/licenses.sh "$app/Contents/Resources/Licenses" work/sdl/macos

if [ -n "$SIGN_AS" ]; then codesign --force --options runtime --timestamp --sign "$SIGN_AS" "$app"
else codesign --force --sign - "$app"; fi
codesign --verify --strict "$app"
sh tools/packages/look_through.sh "$package"

ln -s /Applications "$package/Applications"
image=work/release/ChampyToo-$version-macos.dmg
hdiutil create -quiet -ov -volname "ChampyToo $version" -srcfolder "$package" -format ULFO "$image"
ls -l "$image"
