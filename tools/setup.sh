#!/bin/sh
# Copy the Unicorn library from Python's `unicorn` package to where the app looks for it.
#     pip3 install --user unicorn && sh tools/setup.sh
set -e
cd "$(dirname "$0")/.."
mkdir -p work/lib
folder=$(python3 -c 'import pathlib, unicorn; print(pathlib.Path(unicorn.__file__).parent / "lib")')
cp "$folder"/libunicorn.2.dylib work/lib/
echo "work/lib/libunicorn.2.dylib is in place"
