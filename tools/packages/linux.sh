#!/bin/sh
# Make the package for Linux with Docker, for the processor of this computer or another one.
#     sh tools/packages/linux.sh [arm64|amd64]
#
# The tests that need nothing of the original run there too:
#     docker build -f tools/packages/linux.Dockerfile --target tests .
set -e
cd "$(dirname "$0")/../.."
docker build ${1:+--platform "linux/$1"} -f tools/packages/linux.Dockerfile \
  --build-arg "CHAMPYTOO_BUILD=$(sh tools/packages/name_build.sh)" --output work/release .
ls -l work/release/*.AppImage
