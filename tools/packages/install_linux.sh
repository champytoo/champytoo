#!/bin/sh
# Put the finished program and all that a desktop on Linux wants to know about it into a folder such
# as /usr. The licenses of what is in the program go into share/licenses.
#     sh tools/packages/install_linux.sh PROGRAM FOLDER
set -e
id=io.github.champytoo.champytoo
program=$1
folder=$2
cd "$(dirname "$0")/../.."
install -Dm755 "$program" "$folder/bin/champytoo"
install -Dm644 tools/packages/$id.desktop "$folder/share/applications/$id.desktop"
install -Dm644 tools/packages/$id.metainfo.xml "$folder/share/metainfo/$id.metainfo.xml"
install -Dm644 assets/icon/champytoo.png "$folder/share/icons/hicolor/512x512/apps/$id.png"
