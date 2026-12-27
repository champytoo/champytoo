## Messages that more than one page has.

import display

const
  gameName* = "Championship Manager 97-98"
  needsManager* = Message(heading: "Option Unavailable",
    text: "This option is only available when there are participating managers.")

func tellSaving*(name: string): Message =
  ## The game is being saved, which has this name.
  Message(heading: "Accessing Hard Disk", isLine: true, text: "Saving <" & name & "> data")
