## Let the player look at what a club or a country has done.

import std/options
import ../sim/games
import ../ui/[bars, club_info, display]

type ClubArchive* = ref object of RootObj
  ## Where the history of clubs is kept. `src/offices/` keeps it; in the tests the original can.

proc fail() {.noreturn.} = raise newException(CatchableError, "there is no archive")

method choosePhoto*(archive: ClubArchive; club: ClubId) {.base, gcsafe.} =
  ## Put one of the club's photos behind the next page.
  fail()

method noteBest*(archive: ClubArchive; club: ClubId) {.base, gcsafe.} =
  ## See what the club has done better this season than ever.
  fail()

method readGame*(archive: ClubArchive): Game {.base, gcsafe.} = fail()

method openHistory*(archive: ClubArchive; club: ClubId) {.base, gcsafe.} =
  ## Get the seasons before this one.
  fail()

method readHistory*(archive: ClubArchive; club: ClubId): ClubHistory {.base, gcsafe.} = fail()

proc showClubInfo*(display: Display; archive: ClubArchive; club: ClubId; forgetsJuly: bool) =
  ## Show the pages until the player leaves them.
  archive.openHistory(club)
  var topic = recordsAndFinances
  var choice = none(int) # the first one of the topic
  while true:
    archive.choosePhoto(club)
    if topic == recordsAndFinances and choice.get(0) == 0: archive.noteBest(club)
    let game = archive.readGame
    let history = archive.readHistory(club)
    if choice.isNone: choice = game.chooseFirst(club, history, topic)
    display.show(clubInfoPage(display.lettering, game, club, history, topic, choice, forgetsJuly))
    var number = display.ask
    while number == ord(topic) or choice.isSome and number == firstChoiceTarget + choice.get:
      number = display.ask
    if number == doneTarget: return
    elif number <= ord(high(InfoTopic)):
      topic = InfoTopic.clicked(number)
      choice = none(int)
    elif number != managerTarget: choice = some(number - firstChoiceTarget)
