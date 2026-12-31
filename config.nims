# Settings of the Nim compiler for everything in this repository.

switch("path", thisDir() & "/src")
for package in ["sdl3", "zippy"]: # which `tools/setup.sh` fetches
  switch("path", thisDir() & "/work/packages/" & package & "/src")
switch("dynlibOverride", "SDL3") # it is linked, see `src/app/sdl.nim`
switch("threads", "on")
switch("mm", "atomicArc") # the game has several threads, which share a little

# Fast, but with every check of ranges, indexes and overflow left in: a mistake must not go unseen.
switch("define", "release")
switch("define", "nimStackTraceOverride") # see `src/app/problems.nim`
let isClangOnLinux = defined(linux) and getEnv("CC") == "clang" # or else it is GCC there
let joining = if defined(linux) and not isClangOnLinux: "-flto=auto" else: "-flto=thin"
switch("passC", joining) # one module's small routines within another: half the time
switch("passL", joining)
# Clang can keep what it worked out, as most is the same the next time.
if isClangOnLinux: # CC=clang sh tools/check.sh
  switch("cc", "clang")
  switch("passL", "-fuse-ld=lld -Wl,--thinlto-cache-dir=" & thisDir() & "/work/lto")
elif defined(macosx): switch("passL", "-Wl,-cache_path_lto," & thisDir() & "/work/lto")
when defined(android) or defined(windows): # else Nim ends the program before `src/app/crashes.nim`
  switch("define", "noSignalHandler")
switch("passC", "-ffp-contract=off") # else a Mac rounds sums of products differently from a PC

# The compiler keeps the style: names as they were declared, nothing unused.
switch("styleCheck", "error")
switch("hint", "all:off")
switch("hint", "XDeclaredButNotUsed:on")
switch("hintAsError", "XDeclaredButNotUsed")
switch("warningAsError", "UnusedImport")
switch("warningAsError", "UnreachableCode")
switch("warningAsError", "ProveInit")
switch("warningAsError", "HoleEnumConv") # a number that may be none of an enum's values
switch("warningAsError", "AnyEnumConv") # see `src/sim/lists.nim`
switch("warningAsError", "CycleCreated") # nobody would free what refers to itself

# Every way through a routine has to set its result.
switch("experimental", "strictDefs")
switch("warning", "Uninit:off") # the same for each `var`, which Nim's own library does not keep to

# Everything that is built goes to work/, which is not in the repository.
let name = projectName()
switch("nimcache", thisDir() & "/work/nimcache/" & name)
switch("outdir", thisDir() & "/work/bin")
