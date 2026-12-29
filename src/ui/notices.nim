## Messages that more than one page has.

import display, languages

const gameName* = "Championship Manager 97-98"

func needsManager*(): Message =
  Message(heading: tr"Option Unavailable",
          text: tr"This option is only available when there are participating managers.")

func tellSaving*(name: string): Message =
  ## The game is being saved, which has this name.
  Message(heading: tr"Accessing Hard Disk", isLine: true,
          text: tr("Saving <{name}> data", name = name))
