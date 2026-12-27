## Let the player choose one of the saved games.

import std/[options, sequtils]
import ../ui/[bars, display, start_menu]

func warnOfLoss*(heading: string; slot: Slot; isLine = false): Message =
  ## Is the player sure to lose what is in this slot?
  Message(heading: heading, text: "<" & slot.name & "> will be lost forever. Proceed ?",
          isLine: isLine)

proc chooseSlot*(display: Display; slots: Slots; title: string;
                 onlyUsed: bool): Option[SlotNumber] =
  ## A slot, or none. If there is only one it is taken without asking.
  let slotCount = slots.countIt(it.isUsed or not onlyUsed)
  if slotCount == 0:
    display.tell(Message(heading: title, text: "No saved games exist", isLine: true))
    return none(SlotNumber)
  if slotCount == 1:
    for number, slot in slots:
      if slot.isUsed: return some(number)
  display.show(slotsPage(display.lettering, title, slots, onlyUsed))
  let number = display.ask
  if number == doneTarget: none(SlotNumber) else: some(SlotNumber(number))
