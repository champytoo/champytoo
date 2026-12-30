# The package for Android: `tools/packages/android.sh` builds it. Google's tools do that without its
# larger ones, such as Gradle and Android Studio, as there is only one Java file of our own.
#
# Whoever builds this accepts Google's terms: https://developer.android.com/studio/terms
#
# Debian's packages are those of one day, from an archive that keeps them all.
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979 AS tools
RUN rm /etc/apt/sources.list.d/* \
 && for source in "debian/20261218T000000Z trixie" "debian-security/20261218T000000Z trixie-security"; do \
      echo "deb [check-valid-until=no] http://snapshot.debian.org/archive/$source main"; \
    done > /etc/apt/sources.list \
 && apt-get update -q \
 && apt-get install -qy --no-install-recommends ca-certificates cmake curl gcc git libc6-dev make \
    openjdk-21-jdk-headless perl pkgconf python3 unzip xz-utils zip
ENV ANDROID_HOME=/opt/android
RUN fetch() { \
      curl -fsSL -o /tmp/part.zip "https://dl.google.com/android/repository/$1" \
      && echo "$2  /tmp/part.zip" | shasum -c - \
      && unzip -q /tmp/part.zip -d /opt/android && rm /tmp/part.zip; \
    } \
 && mkdir /opt/android \
 && fetch android-ndk-r28c-linux.zip a7b54a5de87fecd125a17d54f73c446199e72a64 \
 && mv /opt/android/android-ndk-r28c /opt/android/ndk \
 && rm -rf /opt/android/ndk/prebuilt /opt/android/ndk/shader-tools /opt/android/ndk/simpleperf \
 && fetch build-tools_r36.1_linux.zip 936a0d6bd5ae3e2118a7567dddbc95ff67ed46e9 \
 && mv /opt/android/android-* /opt/android/build-tools \
 && fetch platform-36_r02.zip 2c1a80dd4d9f7d0e6dd336ec603d9b5c55a6f576 \
 && mv /opt/android/android-* /opt/android/platform
ENV PATH=/opt/android/build-tools:/opt/android/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH

FROM tools AS build
WORKDIR /build
COPY tools/setup.sh tools/
RUN sh tools/setup.sh
COPY tools/packages/build_sdl.sh tools/packages/
RUN sh tools/packages/build_sdl.sh work/sdl/android -DSDL_SHARED=ON -DSDL_STATIC=OFF \
    -DCMAKE_TOOLCHAIN_FILE=/opt/android/ndk/build/cmake/android.toolchain.cmake \
    -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-26 -DSDL_ANDROID_JAR=OFF
ENV PKG_CONFIG_LIBDIR=/build/work/sdl/android/lib/pkgconfig
COPY . .
ARG CHAMPYTOO_BUILD
RUN sh tools/packages/android_build.sh

# The package has to be signed, and always with the same key. That stays outside of all containers.
FROM build AS sign
RUN --mount=type=secret,id=key --mount=type=secret,id=password \
    for package in work/release/*.apk; do \
      apksigner sign --ks /run/secrets/key --ks-pass file:/run/secrets/password "$package"; \
      apksigner verify "$package"; \
      rm -f "$package.idsig"; \
    done

FROM scratch
COPY --from=sign /build/work/release/*.apk /
