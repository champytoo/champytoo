## What is different on Android: a player has to allow each program to see their files.

{.compile: "android.c".}

proc mayReadFiles*(): cint {.importc: "champytoo_may_read_files", cdecl.}
  ## Can the program see all of the player's files? Not 0 if so.

proc openFileSettings*(): cint {.importc: "champytoo_open_file_settings", cdecl, discardable.}
  ## Let the system show the page where the player can allow it. This does not wait for them.
