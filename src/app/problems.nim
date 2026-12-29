## When something goes wrong that nobody expected: a file for the player to send along, and a word
## on where it is.
##
## It says where in the program it happened, as numbers. To keep the names of all routines at hand
## would make the game three times slower. `docs/RELEASING.md` says how to turn them into names.

import std/[os, strutils, times]
import system/stacktraces
import folders, sdl
from window import showProblem

const fileName = "problem.txt"

when defined(windows):
  proc captureStackBackTrace(skipped, most: uint32; places: ptr pointer; hash: ptr uint32): uint16
      {.importc: "RtlCaptureStackBackTrace", stdcall, dynlib: "kernel32".}
  proc getModuleHandle(name: pointer): pointer
      {.importc: "GetModuleHandleW", stdcall, dynlib: "kernel32".}

  proc listPlaces(places: var openArray[pointer]): int =
    captureStackBackTrace(0, uint32(places.len), addr places[0], nil).int

  proc findStart(): uint = cast[uint](getModuleHandle(nil))
else:
  type SharedObject {.importc: "Dl_info", header: "<dlfcn.h>".} = object
    dli_fbase: pointer

  proc backtrace(places: ptr pointer; most: cint): cint {.importc, header: "<execinfo.h>".}
  proc dladdr(place: pointer; found: var SharedObject): cint {.importc, header: "<dlfcn.h>".}

  proc listPlaces(places: var openArray[pointer]): int =
    backtrace(addr places[0], cint(places.len)).int

  proc findStart(): uint =
    var found = default(SharedObject)
    discard dladdr(cast[pointer](findStart), found)
    cast[uint](found.dli_fbase)

proc noteCallers(most: cint): seq[cuintptr_t] {.nimcall, gcsafe, raises: [], tags: [], noinline.} =
  ## Which routines are running, as distances from where the program begins in memory: that is
  ## somewhere else each time.
  var places {.noinit.}: array[maxStackTraceLines, pointer]
  let start = findStart()
  result = @[]
  for place in places.toOpenArray(0, min(listPlaces(places), most.int) - 1):
    result.add cuintptr_t(cast[uint](place) - start)

registerStackTraceOverrideGetProgramCounters(noteCallers)

proc findOrigin*(problem: ref Exception): string =
  ## Where in the program something was raised.
  var places: seq[string]
  for entry in problem.getStackTraceEntries:
    places.add "0x" & entry.programCounter.toHex.strip(trailing = false, chars = {'0'})
  $problem.name & " at " & places.join(" ")

proc report*(message, origin: string) =
  ## Tell the player what has happened.
  var advice = ""
  try:
    let path = saveFolder() / fileName
    writeFile(path, [programName & " " & version & " on " & hostOS & " " & hostCPU, $now(), message,
                     origin].join("\n") & "\n")
    advice = "\n\nIf you report this, please send this file along: " & path
  except IOError, OSError: discard # then there is only what the player sees now
  try: stderr.writeLine(message & advice)
  except IOError: discard # a program with a window of its own has no such place on Windows
  showProblem(programName, message & advice)
