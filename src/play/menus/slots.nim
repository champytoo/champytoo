## Let the player choose one of the saved games.

import std/[options, sequtils, sugar]
import ../../ui/[bars, display, languages]
import game_shelf

type SavedGame* = object
  ## What the player can go on with.
  slot*: Option[SlotNumber] ## none for the autosave

func warnOfLoss*(heading: string; slot: Slot; isLine = false): Message =
  ## Is the player sure to lose what is in this slot?
  Message(heading: heading, isLine: isLine,
          text: tr("<{name}> will be lost forever. Proceed ?", name = slot.name))

proc ask(display: Display; slots: Slots; title: string; onlyUsed: bool;
         autosave = none(string)): Option[int] =
  ## The target of what the player chooses, if they do. If there is only one it is taken without
  ## asking.
  let slotCount = slots.countIt(it.isUsed or not onlyUsed)
  if slotCount == 0 and autosave.isNone:
    display.tell(Message(heading: title, text: tr"No saved games exist", isLine: true))
    return none(int)
  if slotCount == 1 and autosave.isNone:
    for number, slot in slots:
      if slot.isUsed: return some(int(number))
  display.show(slotsPage(display.lettering, title, slots, onlyUsed, autosave))
  let number = display.ask
  if number == doneTarget: none(int) else: some(number)

proc chooseSlot*(display: Display; slots: Slots; title: string;
                 onlyUsed: bool): Option[SlotNumber] =
  ## A slot, or none.
  display.ask(slots, title, onlyUsed).map(number => SlotNumber(number))

proc chooseGame*(display: Display; slots: Slots; title: string;
                 autosave: Option[string]): Option[SavedGame] =
  ## A game to go on with, or none.
  let number = display.ask(slots, title, onlyUsed = true, autosave)
  if number.isNone: none(SavedGame)
  elif number == some(autosaveTarget): some(SavedGame())
  else: some(SavedGame(slot: some(SlotNumber(number.get))))

proc openGame*(display: Display; shelf: GameShelf; game: SavedGame; heading: string): bool =
  ## Go on with a saved game. False if it cannot be opened, and then the player knows why.
  let name = if game.slot.isSome: shelf.readSlots[game.slot.get].name else: tr"Autosave"
  shelf.store.slot = game.slot
  display.showBusy(Message(heading: heading, isLine: true,
                           text: tr("Restoring <{name}> data", name = name)), noticeableTime)
  result = false
  try:
    if game.slot.isSome: shelf.restore(game.slot.get) else: shelf.restoreAutosave
    result = true
  except SavedGameError as error:
    display.tell(Message(heading: heading, title: name, text: error.msg))
