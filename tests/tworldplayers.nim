## The life of the players of a world, against that in the original.

import std/[options, os, sequtils]
import eventful_days, known_runs, other_seasons, pairs, states, suites, world_days
import host/[computer, live_fixtures, live_game, new_players_bridge, processor]
import mode/backstage
import offices/[doors, own_associations, own_backstage, own_people, own_player_days,
                team_pages]
import original_saves/original_memory
import sim/[fixtures, games, injuries]
import world/guests
from player import doneControl, has
from sim/bugs import pageBugs
from walks import arsenal, chelsea

const
  nameSquads = 0x4C400'u32
  releaseAt = 0x88528'u32
  mistakes = {forgottenPrime, ignoredSkills, markedExchanges, wrongDayForUnder21,
              overflowingDemands}
    ## that the original has
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayBeforeMatches = 19

proc newPlayerDays(path: string; vary: proc (memory: OriginalMemory)): tuple[days: WorldDays,
                                                                           people: OwnPeople] =
  let days = newWorldDays(path, vary)
  (days, newPeople(days.world, days.display, mistakes))

proc compareDay(days: WorldDays; people: OwnPeople; day: int): int {.discardable.} =
  ## Returns how many pages there were.
  days.goTo(day)
  days.compareStep("day " & $day, passDays, proc () = people.letPlayersLive(newDoors()))

proc lookAtAskers(pages: Pair): tuple[pages, askers: int] =
  ## Whoever is asked about a player looks at his page before the answer. All else is only read.
  const (no, yes, factfile) = (0, 1, 2)
  result = (0, 0)
  while pages.original.answer[].isNone:
    inc result.pages
    if pages.original.has(yes) and pages.original.has(factfile):
      inc result.askers
      pages.press(factfile, "the page of who asks")
      pages.press(doneControl, "back to the question")
    pages.press((if pages.original.has(doneControl): doneControl
                 elif result.askers mod 2 == 0: no
                 else: yes), "the answer")

proc openPlayersFrom(doors: Doors; backstage: OwnBackstage) =
  doors.openPlayer = proc (player: PlayerId) = backstage.showPlayer(player, pageBugs)

proc compareWishes(days: WorldDays; people: OwnPeople; day: int) =
  ## A day on which some players ask to leave.
  let doors = newDoors()
  let backstage = days.world.newBackstage(days.display, doors)
  backstage.overflowsDemands = true
  doors.openPlayersFrom(backstage)
  days.openBy(doors)
  days.goTo(day)
  var seen: tuple[pages, askers: int]
  days.compareWalk("day " & $day, passDays, proc () = people.letPlayersLive(doors),
                   proc (pages: Pair) = seen = pages.lookAtAskers)
  check seen.pages > 10 and seen.askers > 1

proc arrangeFriendly(memory: OriginalMemory) =
  ## Let two clubs play each other before the season. That does not count as its beginning.
  memory.addFixture(Fixture(date: Date(year: 1997, month: 7, day: 20), teams: [arsenal, chelsea],
                            competition: memory.readGame.friendlies[0], ground: arsenal))

proc hurtCalledUp(memory: OriginalMemory) =
  ## Let many who are called up be hurt, which nobody knows yet.
  for id, player in memory.readGame.players:
    if player.callUp notin {inNationalTeam, inUnder21Team} or int(id) mod 3 > 0: continue
    var hurt = player
    (hurt.injury, hurt.daysInjured, hurt.isInjuryKnown) = (high(Injury), 200, false)
    hurt.reputation = 190 # so that others hear of it
    memory.writePlayer(id, hurt)

proc varyPermits(memory: OriginalMemory) =
  ## Let it be a year since many came, who are more or less settled.
  let joined = Date(year: 1997, month: 1, day: 15)
  for id, player in memory.readGame.players:
    if int(id) mod 3 > 0: continue
    var other = player
    other.joined = some(joined)
    other.settled = 60 + int(id) div 3 mod 10
    memory.writePlayer(id, other)

proc giveColds(memory: OriginalMemory) =
  ## Let all who are called up be ill, so that others can catch it where they are.
  for id, player in memory.readGame.players:
    if player.callUp notin {inNationalTeam, inUnder21Team}: continue
    var ill = player
    (ill.injury, ill.daysInjured, ill.isInjuryKnown) = (cold, 5, true)
    memory.writePlayer(id, ill)

proc compareSquads(days: WorldDays; people: OwnPeople) =
  days.compareStep("the squads", nameSquads, proc () = people.letCountriesNameSquads)

proc compareIll() =
  ## Let a day pass right after the countries have named their squads, of whom all are ill.
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.setToday(beforeQualifiers))
  let people = newPeople(days.world, days.display, mistakes)
  days.compareSquads(people)
  days.goTo(dayBeforeMatches)
  days.vary(giveColds)
  days.compareStep("the day", passDays, proc () = people.letPlayersLive(newDoors()))
  days.close

proc leaveFew(memory: OriginalMemory; team: ClubId) =
  ## Let a club have too few players.
  const left = 8
  var club = memory.readClub(team)
  for i in left ..< club.squadSize: club.squad[i] = none(PlayerId)
  club.squadSize = left
  for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
  memory.writeClub(team, club)

proc compareRelease() =
  ## Let a club that had too few players release one while its page is open.
  const all = 0
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.leaveFew(arsenal))
  let (world, hosted) = (days.world, days.hosted)
  let people = newPeople(world, days.display, mistakes)
  let id = world.game.clubs[arsenal].squad[0].get
  days.compareStep("the release", proc () =
    hosted.call(fillUpAt, {eax: int(arsenal), edx: all})
    hosted.call(releaseAt, {eax: int(id), edx: int(world.game.freeTransfer.get)}),
    proc () =
      world.fillUpTeam(arsenal)
      people.onNewMarket:
        people.market.release(id, people.market.game.freeTransfer.get, people.books))
  check world.guests.len > 0
  days.close

proc checkOldReports() =
  ## A report leads to somebody who was made up for the match, even when he is gone, but not to the
  ## next one with his number.
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    for team in [arsenal, chelsea]: memory.leaveFew(team))
  let world = days.world
  let backstage = world.newBackstage(days.display, newDoors())
  world.fillUpTeam(arsenal)
  let guest = world.guests[0]
  world.current.match.competition = some(world.game.friendlies[0])
  world.current.match.teams[homeSide].appearances[1].wearer = some(guest.id)
  world.current.names[homeSide][1] = ReportedName(player: some(guest.id),
    firstName: guest.player.firstName, secondName: guest.player.secondName)
  template leadsTo: untyped = backstage.readReport.names[homeSide][1].player
  check leadsTo == some(guest.id)
  world.sendGuestsAway
  check world.guests.len == 0
  check leadsTo == some(guest.id)
  world.fillUpTeam(chelsea)
  check world.guests.anyIt(it.id == guest.id)
  check leadsTo.isNone
  days.close

suite "the life of the players of a world":
  test "is that of the original in a season, and when those may play in Europe who came late":
    let (days, people) = newPlayerDays(findState("1998-01"), proc (memory: OriginalMemory) =
      memory.varyAll
      memory.varyPermits)
    check days.compareDay(people, 15) > 10
    days.compareDay(people, 16)
    days.vary(varyPlayers)
    for day in 17 .. 23: days.compareDay(people, day)
    days.close
  test "is that of the original while national teams play, and at the end of loans":
    let path = stateFolder / "seasons" / "france-italy-spain" / "1998-06"
    let (days, people) = newPlayerDays(path, varyAll)
    check days.compareDay(people, 1) > 10
    days.compareDay(people, 10)
    days.compareSquads(people)
    days.vary(hurtCalledUp)
    days.compareDay(people, 11)
    days.close
  comparedTest "is that of the original when the season begins, with all that players ask":
    let (days, people) = newPlayerDays(mainMenu.makePath, proc (memory: OriginalMemory) =
      memory.varyAll
      memory.arrangeFriendly)
    days.compareWishes(people, 16)
    days.close
  comparedTest "goes on elsewhere for one who is released while others are made up for his team":
    compareRelease()
  test "lead from old reports to those who were made up for the match":
    checkOldReports()

  test "is that of the original when somebody is ill at his country":
    compareIll()
