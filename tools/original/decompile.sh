#!/bin/sh
# Import CM2E16.EXE's flat image into Ghidra and decompile everything to work/ghidra/og/.
# Needs Ghidra (brew install ghidra). `--dump` only redoes the C from the existing project.
set -eu
cd "$(dirname "$0")/../.."
HEADLESS=${GHIDRA_HEADLESS:-$(ls -d /opt/homebrew/Cellar/ghidra/*/libexec/support/analyzeHeadless | tail -1)}
mkdir -p work/ghidra
if [ "${1:-}" = --dump ]; then
    set -- -process og.bin -noanalysis
else
    python3 tools/original/le.py cm9798/CM2E16.EXE --out work/og
    set -- -import work/og.bin -overwrite -processor x86:LE:32:default -cspec gcc \
        -loader BinaryLoader -loader-baseAddr 0x10000 \
        -preScript PrepareImage.java work/og.relocs bdc64 d8e52 fa000 a04ab0
fi
"$HEADLESS" work/ghidra cm "$@" -scriptPath tools/original \
    -postScript DumpAll.java work/ghidra/og > work/ghidra/decompile.log 2>&1
grep DUMPED work/ghidra/decompile.log
