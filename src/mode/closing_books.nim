## Close the books on the last day of a season: what players and clubs have done goes to their
## pasts, and this season is empty again.
##
## There are thousands of them, and each has a place in a file. A game that is closed meanwhile goes
## on with the next one, so that nobody has the same season twice.

import ../sim/lists
import ../ui/[display, notices]

type
  Chapter* = enum
    ofPlayers, ofClubs, ofAll
  Bookmark* = object
    ## Where to go on.
    chapter*: Chapter
    number*: int ## of a player or a club
  BookOffice* = ref object of RootObj
    display*: Display

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method count*(office: BookOffice; chapter: Chapter): int {.base, gcsafe.} =
  ## How many books there are.
  fail()

method remember*(office: BookOffice; bookmark: Bookmark) {.base, gcsafe.} =
  ## A game that is saved from now on goes on from here.
  fail()

method showProgress*(office: BookOffice; done, count: int) {.base, gcsafe.} = fail()

method closePlayer*(office: BookOffice; player: PlayerId) {.base, gcsafe.} =
  ## Put the season into the career of a player.
  fail()

method closeClub*(office: BookOffice; club: ClubId) {.base, gcsafe.} =
  ## Look for records, and put the season to the other ones of a club.
  fail()

method closeAwards*(office: BookOffice) {.base, gcsafe.} = fail()

method closeHallOfFame*(office: BookOffice) {.base, gcsafe.} =
  ## Give those who play the places among the best managers that they have earned by now.
  fail()

method closeEurope*(office: BookOffice) {.base, gcsafe.} =
  ## Rate countries by what their clubs did in Europe.
  fail()

method countSeason*(office: BookOffice) {.base, gcsafe.} = fail()

proc close(office: BookOffice; chapter: Chapter; number: int) =
  case chapter
  of ofPlayers: office.closePlayer(PlayerId(number))
  of ofClubs: office.closeClub(ClubId(number))
  of ofAll:
    office.closeAwards
    office.closeHallOfFame
    office.closeEurope
    office.countSeason

proc goOnClosing*(office: BookOffice; start: Bookmark) =
  ## Do what is left from somewhere on.
  var first = start.number
  for chapter in start.chapter .. high(Chapter):
    let count = office.count(chapter)
    for number in first ..< count:
      office.remember(Bookmark(chapter: chapter, number: number))
      office.close(chapter, number)
      if chapter != ofAll: office.showProgress(number, count)
    first = 0
  office.showProgress(0, 0)

proc closeBooks*(office: BookOffice) =
  ## Do all of it.
  office.display.showBusy(Message(heading: gameName, text: "Updating (pre-season)", isLine: true))
  office.goOnClosing(Bookmark())
