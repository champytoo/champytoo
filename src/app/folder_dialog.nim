## The system's own dialog to choose a folder.
##
## Its answer may come on another thread. So it goes through the library's queue of events, which
## any thread may add to, and is found there like all else that the player does.

import std/[options, os]
import ../ui/folder_answer
import sdl

type FolderDialog* = object
  start: string ## where it begins, which the library may read as long as the dialog is open
  isOpen*: bool

var answerType: uint32 ## of the events with an answer; set before the first dialog opens

proc duplicate(text: cstring): cstring {.importc: "SDL_strdup".}

proc tellAnswer*(userdata: pointer; folders: cstringArray; filter: cint) {.cdecl.} =
  ## What the library calls: without a list it could not ask, and an empty list has no choice.
  var event: Event
  event.user.`type` = answerType
  let kind = if folders == nil: noDialog
             elif folders[0] == nil: noFolder
             else: chosenFolder
  event.user.code = int32(ord(kind))
  if kind == chosenFolder: event.user.data1 = duplicate(folders[0])
  discard pushEvent(event)

proc prepare*() =
  ## Have a type of events of its own for the answers.
  if answerType == 0: answerType = registerEvents(1)

proc open*(dialog: var FolderDialog; window: Window; start: string) =
  ## Ask for a folder, beginning in one if it is there.
  prepare()
  dialog.isOpen = true
  dialog.start = if dirExists(start): start / "" else: ""
  showOpenFolderDialog(tellAnswer, nil, window,
                       if dialog.start == "": nil else: cstring(dialog.start), false)

proc takeAnswer*(dialog: var FolderDialog; event: Event): Option[FolderAnswer] =
  ## What the player has answered, if this event says so.
  if answerType == 0 or event.user.`type` != answerType: return none(FolderAnswer)
  dialog.isOpen = false
  case FolderAnswerKind(event.user.code)
  of chosenFolder:
    let folder = cast[cstring](event.user.data1)
    defer: sdlFree(folder)
    some(chosen($folder))
  of noFolder: some(FolderAnswer(kind: noFolder))
  of noDialog: some(FolderAnswer(kind: noDialog))
