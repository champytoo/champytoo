## Let the player say where the recordings of Championship Manager 2 are, which version 97/98 came
## without.

import std/os
import ../../io/sound_files
import ../../ui/[display, folder_pages, languages]
import ../../world/game_store
import folder_search, game_shelf

func has(recordings: Recordings; sound: Preference): bool =
  case sound
  of crowdSounds: recordings.hasNoises
  of spokenComments: recordings.hasSpeeches
  else: true

proc describe(recordings: Recordings; sound: Preference): Finds =
  ## What the page of a folder says.
  if recordings.has(sound):
    Finds(subtitle: tr"Choose a Folder", advice: tr"The sounds are here.",
          rows: @[FolderRow(name: tr"Use This Folder", note: tr"Sounds", isFind: true)])
  else:
    Finds(subtitle: tr"Choose a Folder",
          advice: tr"The sounds are not here. They are in the folder with <CM2.EXE>.")

proc findSounds*(display: Display; store: GameStore; sound: Preference): bool =
  ## Is there what the player wants to hear? If not, they can look for it. The folder is remembered.
  let known = store.soundFolder
  if known != "" and openRecordings(known).has(sound): return true
  let home = Place(name: tr"Your Home Folder", folder: getHomeDir())
  let search = FolderSearch(title: tr"Sounds Of Matches",
    question: tr"Where Is Championship Manager 2 ?", places: @[home],
    prompt: tr"Please enter full path name of directory", typed: known,
    look: proc (folder: string): Finds = openRecordings(folder).describe(sound),
    take: proc (folder: string; row: int): bool =
      store.keepSoundFolder(folder)
      true)
  display.search(search)
