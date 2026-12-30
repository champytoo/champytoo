# The package for Windows: `tools/packages/windows.sh` builds it. A compiler on Linux makes it, as a
# computer with Windows is neither needed nor easier.
#
# The program uses the C library that is a part of Windows since version 10.
#
# Debian's packages are those of one day, from an archive that keeps them all.
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979 AS setup
ARG compiler=20261215
RUN rm /etc/apt/sources.list.d/* \
 && for source in "debian/20261218T000000Z trixie" "debian-security/20261218T000000Z trixie-security"; do \
      echo "deb [check-valid-until=no] http://snapshot.debian.org/archive/$source main"; \
    done > /etc/apt/sources.list \
 && apt-get update -q \
 && apt-get install -qy --no-install-recommends ca-certificates cmake curl gcc git libc6-dev make \
    ninja-build perl pkgconf python3 xz-utils zip
RUN case $(uname -m) in \
      x86_64) checksum=7f4e94c4c3a22644d55d161c15c3c0cb4aae2373a83af87e460bb8c0af7058be ;; \
      aarch64) checksum=8285046ceb5fb848bcdb8db2bdaef075725453b128ab339f8d4498140dd62eb5 ;; \
    esac \
 && name=llvm-mingw-$compiler-ucrt-ubuntu-22.04-$(uname -m) \
 && curl -fsSL -o /tmp/compiler.tar.xz \
    "https://github.com/mstorsjo/llvm-mingw/releases/download/$compiler/$name.tar.xz" \
 && echo "$checksum  /tmp/compiler.tar.xz" | shasum -a 256 -c - \
 && mkdir /opt/windows \
 && tar xf /tmp/compiler.tar.xz -C /opt/windows --strip-components 1 \
 && rm /tmp/compiler.tar.xz
ENV PATH=/opt/windows/bin:$PATH
WORKDIR /build
COPY tools/setup.sh tools/
RUN sh tools/setup.sh
COPY tools/packages/build_sdl.sh tools/packages/
RUN sh tools/packages/build_sdl.sh work/sdl/windows -DCMAKE_SYSTEM_NAME=Windows \
    -DCMAKE_SYSTEM_PROCESSOR=x86_64 -DCMAKE_C_COMPILER=x86_64-w64-mingw32-clang \
    -DCMAKE_CXX_COMPILER=x86_64-w64-mingw32-clang++ -DCMAKE_RC_COMPILER=x86_64-w64-mingw32-windres
ENV PKG_CONFIG_LIBDIR=/build/work/sdl/windows/lib/pkgconfig
COPY . .

# The tests that need nothing of the original, to run them on Windows.
FROM setup AS compile-tests
RUN sh tools/packages/windows_build.sh tests
FROM scratch AS tests
COPY --from=compile-tests /build/work/release/free_tests.exe /

FROM setup AS build
ARG CHAMPYTOO_BUILD
RUN sh tools/packages/windows_build.sh

FROM scratch
COPY --from=build /build/work/release/*.zip /
