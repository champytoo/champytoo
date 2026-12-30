#!/bin/sh
# Make the package for Windows with Docker: a folder with one program in a .zip file.
#     sh tools/packages/windows.sh
#
# The tests that need nothing of the original can be made into a program to run on Windows:
#     sh tools/packages/windows.sh tests
set -e
cd "$(dirname "$0")/../.."
docker build --platform "linux/$(docker version -f '{{.Server.Arch}}')" \
  ${1:+--target "$1"} -f tools/packages/windows.Dockerfile \
  --build-arg "CHAMPYTOO_BUILD=$(sh tools/packages/name_build.sh)" --output work/release .
ls -l work/release/*.zip work/release/*.exe 2> /dev/null
