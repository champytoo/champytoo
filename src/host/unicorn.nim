## The few functions of the Unicorn emulator library that `processor` needs.
##
## `tools/setup.sh` puts the library in place. It goes when nothing of the original runs any more.

import std/os

const library = currentSourcePath.parentDir.parentDir.parentDir / "work" / "lib" /
    "libunicorn.2.dylib"

type
  Engine* = distinct pointer
  HookHandle* = csize_t
  DescriptorTable* = object
    selector*: uint16
    base*: uint64
    limit*, flags*: uint32
  PageEntry* = object
    address*: uint64
    rights*: cint

{.push importc, cdecl, dynlib: library.}
proc uc_open*(architecture, mode: cint; engine: ptr Engine): cint
proc uc_close*(engine: Engine): cint
proc uc_strerror*(code: cint): cstring
proc uc_mem_map_ptr*(engine: Engine; address, size: uint64; rights: uint32; at: pointer): cint
proc uc_reg_read*(engine: Engine; number: cint; value: pointer): cint
proc uc_reg_write*(engine: Engine; number: cint; value: pointer): cint
proc uc_emu_start*(engine: Engine; first, last, timeout: uint64; count: csize_t): cint
proc uc_emu_stop*(engine: Engine): cint
proc uc_ctl*(engine: Engine; control: uint32): cint {.varargs.}
proc uc_hook_add*(engine: Engine; hook: ptr HookHandle; kind: cint; callback, data: pointer;
                  first, last: uint64): cint {.varargs.}
{.pop.}
