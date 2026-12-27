## The original's pages with a message and with a question, called by the port.

import host/page_display
import sim/lists
import ui/display
import player, states, suites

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

suite "messages":
  setup:
    let player = restore(mainMenu)

  test "are shown until they were read":
    for title in ["Title", ""]: player.tell(title)

  test "can ask for yes or no":
    check player.askYesOrNo(yesControl) == "true"
    check player.askYesOrNo(noControl) == "false"
