## What the pages of news say about players.
##
## Needs nothing of the original.

import std/[options, strutils]
import sim/[games, lists, players]
import sim/players/[complaints, reports]
import suites
import ui/report_texts

const
  (hurst, rotherham) = (PlayerId(0), ClubId(0))
  wellSettled = 80 ## with ten less, as for somebody who is listed, he would only be unhappy

func gameWith(status: TransferStatus): Game =
  ## A club with one player, who is left out of the side.
  result = Game()
  result.clubs.items = @[Club(englishLongName: "Rotherham United")]
  result.players.items = @[Player(firstName: "Paul", secondName: "Hurst", club: some(rotherham),
                                  settled: wellSettled, transferStatus: status)]

func ask(kind: ReportKind; status: TransferStatus): string =
  gameWith(status).write(Report(kind: kind, player: hurst, team: rotherham,
                                complaint: wantsToPlay)).text

suite "what players ask for":
  test "has the same reason, whether they have to be listed or not":
    const reason = "He is angry at being left out of the side."
    check reason in ask(asksToLeave, undecided)
    check reason in ask(hasToBeListed, wantsToGo)
  test "counts somebody who is listed as less settled on their own page":
    check gameWith(undecided).players[hurst].summarizeComplaint(wantsToPlay) !=
      gameWith(wantsToGo).players[hurst].summarizeComplaint(wantsToPlay)
