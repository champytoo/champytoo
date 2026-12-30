#!/bin/sh
# Compile the programs for graphics cards in `src/app/shaders/` for each kind of card: `.metal` for
# Macs, `.spv` for Vulkan (Linux, Steam Deck) and `.dxil` for Direct3D 12 (Windows). Do this after
# you change one of the `.hlsl` files, and commit the results: building the game needs no compiler
# for them.
#     sh tools/assets/compile_shaders.sh
#
# It needs Docker, and puts nothing outside of it. The compiler is Microsoft's (dxc), one exact
# version, which there is for Intel processors only. Khronos' spirv-cross makes the program for Macs
# from the one for Vulkan.
set -e
cd "$(dirname "$0")/../.."
docker build --platform linux/amd64 -t champytoo-shaders - <<'END'
FROM amd64/debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl spirv-cross spirv-tools
RUN release=https://github.com/microsoft/DirectXShaderCompiler/releases/download/v1.10.2611 && \
    archive=linux_dxc_2026_11_25.x86_x64.tar.gz && \
    checksum=71ee050836a94a9086dd8dfae37c7aa82e7bec55743f4601c3c38d6fb648f005 && \
    curl -fLO $release/$archive && echo "$checksum  $archive" | sha256sum -c - && \
    mkdir /dxc && tar xzf $archive -C /dxc && rm $archive
END
docker run --rm --platform linux/amd64 -v "$PWD/src/app/shaders:/shaders" -w /shaders \
    champytoo-shaders sh -e -c '
  export LD_LIBRARY_PATH=/dxc/lib
  for source in shrink monitor; do
    /dxc/bin/dxc -T ps_6_0 -E main -O3 -Wno-ignored-attributes -Fo $source.dxil $source.hlsl
    /dxc/bin/dxc -T ps_6_0 -E main -O3 -spirv -fspv-target-env=vulkan1.0 -fvk-use-dx-layout \
        -Fo $source.spv $source.hlsl
    spirv-val --target-env vulkan1.0 $source.spv
    spirv-cross $source.spv --msl --msl-version 20100 --output $source.metal
  done'
ls -l src/app/shaders
