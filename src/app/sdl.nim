## The SDL 3 library, and what the system wants to know about the program.

import std/strutils
import sdl3

export sdl3 except Color, GamepadButton, Palette

# --- Library ---

{.passL: staticExec("pkg-config --libs sdl3").} # `config.nims` keeps it from being looked for later

type SdlError* = object of CatchableError

proc ensure*(worked: bool) =
  ## Raise the library's own message unless something worked.
  if not worked: raise newException(SdlError, $getError())

# --- About ---
# The name of the program, and what else the system wants to know about it.

const
  programName* = "ChampyToo"
  identifier = "io.github.champytoo.champytoo" ## its files on Linux and Macs have this name too
  description = staticRead("../../champytoo.nimble")
  icon = staticRead("../../assets/icon/champytoo.png")

func findVersion(): string =
  result = ""
  for line in description.splitLines:
    if line.startsWith("version"): result = line.split('"')[1]

const
  version* = findVersion()
  build* = staticExec("sh ../../tools/packages/name_build.sh")
    ## what it was made from, such as "1d26041" or "1d26041 changed"

proc introduce*() = ensure setAppMetadata(programName, version, identifier)
  ## Tell SDL which program this is, before anything else. The desktops of Linux find the icon of a
  ## window by this.

proc showIcon*(window: Window) =
  ## Give a window its icon. Macs take it from the app itself, with the right corners.
  if defined(macosx): return
  let surface = loadPNG_IO(ioFromConstMem(cstring(icon), csize_t(icon.len)), true)
  ensure surface != nil
  discard setWindowIcon(window, surface) # not every desktop can show it
  destroySurface(surface)
