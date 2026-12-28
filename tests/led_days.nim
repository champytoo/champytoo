## Days of matches in a world in which persons lead teams, against those of the original alone: the
## same pages all the time, the same luck, and the same game afterwards.

import std/[options, os, sequtils]
import known_runs, match_days, match_leaders, match_offices, mended_slips, pairs, states, walks,
    world_days
import host/[clock, computer, live_random]
import original_saves/original_memory
import mode/football_year
import offices/own_year_office
import sim/[contests, matches, random]
import world/worlds except Player

type Led* = object
  ## How a day went.
  seen*: set[Sight]
  matches*: seq[Match] ## of those who lead a team, or that were watched

proc newLedDays(month: string; teams: seq[ClubId]; luck: int): WorldDays =
  proc prepare(memory: OriginalMemory) =
    memory.lengthenDash
    memory.shareFamilyNames
    memory.writeRandom(Random(state: uint32(luck)))
    for person, team in teams: memory.appoint(team, person)
  result = newWorldDays(seasonFolder / month, prepare)
  if not isAlone(): result.hosted.tellNamesakesApart
  for computer in [result.hosted, result.screen]: computer.clock.setStep(matchStep)

proc playLed*(month: string; day: int; teams: seq[ClubId]; luck = 1;
             change: proc (memory: OriginalMemory) = nil): Led =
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
