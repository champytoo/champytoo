## The life of the players of a world, against that in the original.

import std/[options, os]
import countries, eventful_days, pairs, states, suites, world_days
import host/[computer, live_fixtures, live_game, new_players_bridge, processor]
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
  mistakes = {forgottenPrime, markedExchanges, wrongDayForUnder21} ## that the original has
  beforeQualifiers = Date(year: 1997, month: 8, day: 10)
  dayBeforeMatches = 19

proc compareLives(path: string; daysToSee: openArray[int];
                  vary: proc (memory: OriginalMemory)): int =
  let days = newWorldDays(path, vary)
  let people = newPeople(days.world, days.display, mistakes)
  result = 0
  for day in daysToSee:
    days.goTo(day)
    result += days.compareStep("day " & $day, passDays, proc () = people.letPlayersLive(newDoors()))
  days.close

proc lookAtAskers(pages: Pair): int =
  ## Whoever is asked about a player looks at his page before the answer. All else is only read.
  ## Returns how many players asked.
  const (yes, factfile) = (1, 2)
  result = 0
  while pages.original.answer[].isNone:
    if pages.original.has(yes) and pages.original.has(factfile):
      inc result
      pages.press(factfile, "the page of who asks")
      pages.press(doneControl, "back to the question")
    pages.press((if pages.original.has(doneControl): doneControl else: yes), "the answer")

proc openPlayersFrom(doors: Doors; backstage: OwnBackstage) =
  doors.openPlayer = proc (player: PlayerId) = backstage.showPlayer(player, pageBugs)

proc compareWishes(path: string; day: int): int =
  ## Returns how many players ask to leave.
  let days = newWorldDays(path, varyAll)
  let doors = newDoors()
  let backstage = days.world.newBackstage(days.display, doors)
  doors.openPlayersFrom(backstage)
  days.openBy(doors)
  days.goTo(day)
  let people = newPeople(days.world, days.display, mistakes)
  var count: int
  days.compareWalk("a day with questions", passDays, proc () = people.letPlayersLive(doors),
                   proc (pages: Pair) = count = pages.lookAtAskers)
  result = count
  days.close

proc arrangeFriendly(memory: OriginalMemory) =
  ## Let two clubs play each other before the season. That does not count as its beginning.
  memory.addFixture(Fixture(date: Date(year: 1997, month: 7, day: 20), teams: [arsenal, chelsea],
                            competition: memory.readGame.friendlies[0], ground: arsenal))

proc giveColds(memory: OriginalMemory) =
  ## Let all who are called up be ill, so that others can catch it where they are.
  for id, player in memory.readGame.players:
    if player.callUp notin {inNationalTeam, inUnder21Team}: continue
    var ill = player
    (ill.injury, ill.daysInjured, ill.isInjuryKnown) = (cold, 5, true)
    memory.writePlayer(id, ill)

proc compareIll() =
  ## Let a day pass right after the countries have named their squads, of whom all are ill.
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    memory.goTo(beforeQualifiers))
  let people = newPeople(days.world, days.display, mistakes)
  days.compareStep("the squads", nameSquads, proc () = people.letCountriesNameSquads)
  days.goTo(dayBeforeMatches)
  days.vary(giveColds)
  days.compareStep("the day", passDays, proc () = people.letPlayersLive(newDoors()))
  days.close

proc compareRelease() =
  ## Let a club that had too few players release one while its page is open.
  const (left, all) = (8, 0)
  let days = newWorldDays(mainMenu.makePath, proc (memory: OriginalMemory) =
    var club = memory.readClub(arsenal)
    for i in left ..< club.squadSize: club.squad[i] = none(PlayerId)
    club.squadSize = left
    for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
    memory.writeClub(arsenal, club))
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

suite "the life of the players of a world":
  test "is that of the original when those may play in Europe who came late":
    check compareLives(findState("1998-01"), [15, 16], varyAll) > 10
  test "is that of the original while national teams play":
    check compareLives(stateFolder / "seasons" / "france-italy-spain" / "1998-06", [10],
                       varyAll) > 10
  test "is that of the original when the season begins":
    check compareLives(mainMenu.makePath, [16], proc (memory: OriginalMemory) =
      memory.varyAll
      memory.arrangeFriendly) > 10
  test "has the pages of the original when somebody asks to leave":
    check compareWishes(mainMenu.makePath, 16) > 0
  test "goes on elsewhere for one who is released while others are made up for his team":
    compareRelease()

  test "is that of the original when somebody is ill at his country":
    compareIll()
