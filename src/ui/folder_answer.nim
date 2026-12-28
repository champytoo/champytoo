## What becomes of the question for a folder.

type
  FolderAnswerKind* = enum
    chosenFolder
    noFolder ## the player has changed their mind
    noDialog ## the system has no way to ask, so the game has to do it itself
  FolderAnswer* = object
    case kind*: FolderAnswerKind
    of chosenFolder: folder*: string
    of noFolder, noDialog: discard

func chosen*(folder: string): FolderAnswer = FolderAnswer(kind: chosenFolder, folder: folder)
