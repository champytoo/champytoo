# The package for Linux, an AppImage: `tools/packages/linux.sh` builds it.
#
# Debian 11 is old on purpose. A program that is built there runs wherever the C library is 2.31 or
# newer, such as on Ubuntu 20.04 and all that came later. Nothing of Debian gets into the package.
# Its backports know the newer ways to play sound and to draw the frame of a window. All packages come
# from archives that keep them, as the usual servers are giving this version up.
FROM debian:bullseye-slim@sha256:e5b6442dd2e9684cf5e87d8338b5968f3b348636fc0be6d7850a381e3731a2bd AS setup
RUN snapshot=http://snapshot.debian.org/archive \
 && for source in "$snapshot/debian/20260824T000000Z bullseye" \
      "$snapshot/debian-security/20260824T000000Z bullseye-security" \
      "http://archive.debian.org/debian bullseye-backports"; do \
      echo "deb [check-valid-until=no] $source main"; \
    done > /etc/apt/sources.list \
 && apt-get update -q \
 && apt-get install -qy --no-install-recommends ca-certificates curl gcc git libc6-dev make pkg-config \
    squashfs-tools xz-utils \
    libasound2-dev libdbus-1-dev libdrm-dev libegl1-mesa-dev libgbm-dev libgl1-mesa-dev \
    libgles2-mesa-dev libibus-1.0-dev libpulse-dev libudev-dev libwayland-dev libx11-dev \
    libxcursor-dev libxext-dev libxfixes-dev libxi-dev libxkbcommon-dev libxrandr-dev libxss-dev \
    libxtst-dev \
 && apt-get install -qy --no-install-recommends -t bullseye-backports cmake libdecor-0-dev \
    libpipewire-0.3-dev
WORKDIR /build
COPY tools/setup.sh tools/
RUN sh tools/setup.sh
COPY tools/packages/build_sdl.sh tools/packages/
RUN sh tools/packages/build_sdl.sh work/sdl/linux -DSDL_JACK=OFF -DSDL_SNDIO=OFF
ENV PKG_CONFIG_PATH=/build/work/sdl/linux/lib/pkgconfig
COPY . .

# One test needs a folder that it must not write to, and nobody can forbid that to root.
FROM setup AS tests
RUN useradd -m player && chown player . && chown -R player work
USER player
ENV SDL_VIDEO_DRIVER=dummy
RUN sh tools/check.sh --free-tests "$(nproc)"

FROM setup AS build
ARG CHAMPYTOO_BUILD
RUN sh tools/packages/appimage.sh

FROM scratch
COPY --from=build /build/work/release/*.AppImage /
