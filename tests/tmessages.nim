## The original's pages with a message, with a question and for typing, called by the port.

import std/unittest
import host/page_display
import sim/lists
import ui/display
import player, states

const
  arsenal = ClubId(592)
  noControl = 0
  yesControl = 1

proc open(player: Player; question: proc (display: Display): string {.gcsafe.}): ref string =
  ## Let a page of the original wait for the player. What it leads to comes with the answer.
  let answer = new string
  answer[] = "unanswered"
  player.perform(proc () = answer[] = question(player.computer.newHostDisplay))
  answer

proc tell(player: Player; title: string) =
  let message = Message(team: arsenal, title: title, text: "Müller")
  let answer = player.open(proc (display: Display): string = display.tell(message))
  check player.controlNumbers == [doneControl]
  check answer[] == "unanswered"
  player.press(doneControl)
  check answer[] == ""

proc askYesOrNo(player: Player; number: int): string =
  ## What comes back when this control is pressed.
  let question = Message(team: arsenal, title: "Title", text: "Really?")
  let answer = player.open(proc (display: Display): string = $display.confirm(question))
  check answer[] == "unanswered"
  player.press(number)
  answer[]

proc letType(player: Player; text: string): string =
  let typed = player.open(proc (display: Display): string = display.letType("Title", "A name", 6))
  player.typeText(text)
  typed[]

suite "messages":
  setup:
    let player = restore(mainMenu)

  test "are shown until they were read":
    for title in ["Title", ""]: player.tell(title)

  test "can ask for yes or no":
    check player.askYesOrNo(yesControl) == "true"
    check player.askYesOrNo(noControl) == "false"

  test "can ask for a text of a limited length":
    check player.letType("Arsenal") == "Arsena"
