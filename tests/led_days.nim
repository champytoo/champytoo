## Days of matches in a world in which persons lead teams, against those of the original alone: the
## same pages all the time, the same luck, and the same game afterwards.

import std/[options, os, sequtils, tables]
import match_days, match_offices, pairs, states, match_leaders, walks, world_days
import host/[clock, computer, guest_memory, layout, live_game, live_names, live_random]
import mode/football_year
from sim/name_book import familyNames
import offices/own_year_office
import sim/[contests, matches, random]
import world/worlds except Player

type Led* = object
  ## How a day went.
  seen*: set[Sight]
  matches*: seq[Match] ## of those who lead a team, or that were watched

proc shareFamilyNames(memory: GuestMemory) =
  ## The original has some family names twice in its list, and takes players with the one and the
  ## other for no namesakes. The port knows better: let there be only one of each. That goes for
  ## players who are made up later too.
  const familyNameAt = 4 ## in the record of a player
  var first: Table[string, Address]
  proc share(place: Address; space = 0'u32) =
    ## In the list each name has a space in front of it.
    let text = memory.read(place, Address) + space
    memory.write(place, first.mgetOrPut(memory.readText(text), text) - space)
  let count = int(memory.read(nameCount, uint32))
  let names = memory.view(nameRecords, count, NameRecord)
  for i in 0 ..< count:
    if names[i].kind == uint8(ord(familyNames)):
      share(nameRecords + Address(i * sizeof(NameRecord)), space = 1)
  for id in 0 ..< memory.countPlayers: share(PlayerId(id).placeOf.address + familyNameAt)

proc newLedDays(month: string; teams: seq[ClubId]; luck: int): WorldDays =
  proc prepare(memory: GuestMemory) =
    memory.lengthenDash
    memory.shareFamilyNames
    memory.writeRandom(Random(state: uint32(luck)))
    for person, team in teams: memory.appoint(team, person)
  result = newWorldDays(seasonFolder / month, prepare)
  result.prepareMatches
  for computer in [result.hosted, result.screen]: computer.clock.setStep(matchStep)

proc playLed*(month: string; day: int; teams: seq[ClubId]; luck = 1;
             change: proc (memory: GuestMemory) = nil): Led =
  ## Let persons lead these teams through a day of a month. `change` can do something before it.
  let days = month.newLedDays(teams, luck)
  let own = days.newMatchOffice(differsWhenWatched = true)
  days.goTo(day)
  days.prepareNotes
  if change != nil: days.vary(change)
  let leader = days.newLeader(luck)
  let where = month & "-" & $day
  days.compareWalk("the matches of " & where, playMatchesAt,
                   own = proc () = own.perform(matchesArePlayed),
                   walk = proc (pages: Pair) = leader.lead(pages, where))
  days.compareStep("the tables of " & where, orderTablesAt,
                   proc () = own.perform(tablesAreOrdered))
  result.seen = leader.seen
  for fixture in days.world.calendar.fixturesOn(days.world.game.today.get):
    if fixture.report.isSome and (fixture.isToBeShown or fixture.teams.anyIt(it in teams)):
      result.matches.add days.world.reports[fixture.report.get - 1].match
  days.close

func has*(led: Led; kind: IncidentKind): bool =
  led.matches.anyIt(it.incidents.anyIt(it.kind == kind))

func isMatchOf*(match: Match; home, away: ClubId): bool =
  match.teams[homeSide].club == some(home) and match.teams[awaySide].club == some(away)
