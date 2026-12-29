## When the game is saved, and what the player is asked or told about it first.

import ../../ui/[display, languages, notices]

type Occasion* = enum
  ## Why the game is saved.
  silently, wanted, fourWeeksLater, beforeStatistics, afterStatistics

func about(text: string): Message = Message(heading: gameName, title: tr"Save Game", text: text)

proc isSavingMeant*(display: Display; occasion: Occasion): bool =
  ## Whether to save the game. Asks the player if need be.
  case occasion
  of silently, wanted: result = true
  of fourWeeksLater:
    result = display.confirm(about(tr"It is now four weeks since you last saved the game data." &
      " >" & tr"Save game now ?"))
  of beforeStatistics:
    result = display.confirm(about(tr("The computer is now going to update some in-game " &
      "stats. This may take a few minutes depending on the speed of your computer.") & " >" &
      tr"Save game now ?"))
  of afterStatistics:
    display.tell(about(tr("The in-game stats have now been updated. The computer is now going " &
      "to save the game data.")))
    result = true
