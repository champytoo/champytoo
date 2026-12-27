## Hold the matches of a day.
##
## First come those that the player sees something of. While the others are played, their results
## appear one by one. Only when all are over do they count for tables, clubs and players.
##
## A match can take long, with pages that wait for the player. So nobody waits for it here: whoever
## has done something says so with `goOn`, and that begins what is next.

import std/options
import ../sim/[fixtures, lists]
export fixtures

type
  Stage* = enum
    ownMatches ## of persons, and what they want to watch
    otherMatches
    aftermath ## of all matches
  MatchOffice* = ref object of RootObj
    ## Those who hold matches, and settle what follows from them.

proc fail() {.noreturn.} = raise newException(CatchableError, "nobody is there to do this")

method listMatches*(office: MatchOffice): seq[Fixture] {.base, gcsafe.} =
  ## The matches of today as they are now.
  fail()

method isLedByPerson*(office: MatchOffice; team: ClubId): bool {.base, gcsafe.} = fail()

method play*(office: MatchOffice; place: int; stage: Stage) {.base, gcsafe.} =
  ## Begin to play a match. When it is over, `goOn` is called.
  fail()

method hasPlayersOfPerson*(office: MatchOffice; team: ClubId): bool {.base, gcsafe.} =
  ## Has it players on loan from a club that a person leads?
  fail()

method isInPlayedLeague*(office: MatchOffice; team: ClubId): bool {.base, gcsafe.} = fail()

method playAtOnce*(office: MatchOffice; place: int) {.base, gcsafe.} =
  ## Play a match from its beginning to its end.
  fail()

method settle*(office: MatchOffice; place: int) {.base, gcsafe.} =
  ## Begin to let a result count. When that is done, `goOn` is called.
  fail()

method announce*(office: MatchOffice; match: Fixture; percent: int) {.base, gcsafe.} =
  ## Show a result, and how many of the matches are over by now.
  fail()

method fileReport*(office: MatchOffice; match: Fixture) {.base, gcsafe.} =
  ## Keep the report of a match.
  fail()

method finish*(office: MatchOffice) {.base, gcsafe.} =
  ## The matches of the day are over.
  fail()

proc isOwn(office: MatchOffice; match: Fixture): bool =
  ## Does the player see something of it?
  office.isLedByPerson(match.teams[homeSide]) or office.isLedByPerson(match.teams[awaySide]) or
    match.isToBeShown

proc canPlayAside(office: MatchOffice; match: Fixture): bool =
  ## Is it one of which nobody wants to see more than the result?
  result = not match.isPlayed and not office.isOwn(match)
  for team in match.teams:
    result = result and not office.hasPlayersOfPerson(team) and office.isInPlayedLeague(team)

proc playAnother*(office: MatchOffice) =
  ## While a match is shown, let the next one that is of interest be played, so that there is a
  ## result to tell from elsewhere.
  for match in office.listMatches:
    if office.canPlayAside(match):
      office.playAtOnce(match.place)
      return

proc announce(office: MatchOffice; matches: seq[Fixture]; place: int) =
  office.announce(matches[place], (place + 1) * 100 div matches.len)

proc goOnFrom(office: MatchOffice; stage: Stage; first: int) =
  ## Begin the next thing that takes a while, from this match of the stage on.
  let matches = office.listMatches
  var first = first
  for stage in stage .. high(Stage):
    for place in first ..< matches.len:
      case stage
      of ownMatches:
        if office.isOwn(matches[place]):
          office.play(place, stage)
          return
      of otherMatches:
        if not matches[place].isPlayed:
          office.play(place, stage)
          return
        office.announce(matches, place)
      of aftermath:
        office.settle(place)
        return
    first = 0
  office.finish

proc open*(office: MatchOffice) = office.goOnFrom(ownMatches, 0)
  ## Begin with the matches of today.

proc goOn*(office: MatchOffice; stage: Stage; place: int) =
  ## The match at this place is played, or settled in the last stage: go on with what is next.
  let matches = office.listMatches
  case stage
  of ownMatches: discard
  of otherMatches: office.announce(matches, place)
  of aftermath:
    if matches[place].report.isSome: office.fileReport(matches[place])
  office.goOnFrom(stage, place + 1)
