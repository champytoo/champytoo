## The SDL 3 library, with its own message when something does not work.

{.passL: staticExec("pkg-config --libs sdl3").} # `config.nims` keeps it from being looked for later

import sdl3
export sdl3 except Color, GamepadButton, Palette ## of which the game has its own

type SdlError* = object of CatchableError

proc ensure*(worked: bool) =
  ## Raise the library's own message unless something worked.
  if not worked: raise newException(SdlError, $getError())
