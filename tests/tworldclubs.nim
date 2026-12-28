## What the days bring to the clubs of a world, against the same in the original.

import std/[options, os]
import eventful_days, known_runs, states, suites, world_days
import host/live_game
import pairs
import original_saves/[addresses, original_memory]
import sim/[calendar, deadlines, games]
from walks import appoint, arsenal, barcelona, chelsea
import offices/[own_club_days, own_people, own_transfer_office]
from player import close, computer

const
  passDay = 0x7B000'u32
  goShopping = 0x7BB28'u32 ## which begins with the news of deadlines
  seasonsBegunAt = 0xA44978'u32.listed
  mistakes = {low(YearMistake) .. high(YearMistake)}

proc unsettle(memory: OriginalMemory) =
  ## Let people lead some clubs, and every third player be as unhappy where he is as one can be,
  ## and easily hurt. Every fifth of these has come too late to play this season.
  const (leastSettled, mostProne) = (-100, 20)
  let game = memory.readGame
  var people = 0
  for team in [arsenal, barcelona, chelsea]:
    if game.clubs[team].manager.isNone: continue
    memory.appoint(team, people)
    inc people
  for id, player in game.players:
    if int(id) mod 3 > 0: continue
    var changed = player
    changed.settled = leastSettled
    changed.attributes[injuryProneness] = mostProne
    memory.writePlayer(id, changed)
    if int(id) mod 5 == 0: memory.barFromCups(id)

proc callFamous(memory: OriginalMemory) =
  ## Let the lower divisions of England, which are played, be those of other countries that have
  ## money from television.
  const
    (englishFirstAt, englishSecondAt, englishThirdAt) = (0xA4492B'u32, 0xA4492C'u32, 0xA4492D'u32)
    (scottishFirstAt, germanFirstAt, frenchFirstAt) = (0xA4493E'u32, 0xA44931'u32, 0xA4492E'u32)
  for (other, own) in [(scottishFirstAt, englishFirstAt), (germanFirstAt, englishSecondAt),
                       (frenchFirstAt, englishThirdAt)]:
    memory.write(other.listed, memory.read(own.listed, int8))
  memory.write(seasonsBegunAt, 1'u8)

proc compareClubs(path: string; dates: openArray[Date];
                  vary: proc (memory: OriginalMemory) = nil): int {.discardable.} =
  ## Returns how many pages there were.
  let days = newWorldDays(path, proc (memory: OriginalMemory) =
    memory.unsettle
    if vary != nil: memory.vary)
  let people = newPeople(days.world, days.display, mistakes)
  result = 0
  for date in dates:
    days.goTo(date)
    result += days.compareStep($date, passDay, proc () = people.letClubsLive)
  days.close

proc compareDeadlines(dates: openArray[Date]): int =
  ## Returns how much news there was.
  let days = newWorldDays(seasonFolder / "1998-03", unsettle)
  let people = newPeople(days.world, days.display, mistakes)
  result = 0
  for date in dates:
    days.goTo(date)
    result += days.compareStep($date, goShopping, proc () =
      people.tellDeadlines
      people.letClubsShop)
  days.close

suite "the days of the clubs of a world":
  comparedTest "are those of the original on Sundays, and at the ends of months":
    compareClubs(findState("1998-02"), [Date(day: 22, month: 2, year: 1998),
      Date(day: 28, month: 2, year: 1998), Date(day: 30, month: 11, year: 1997),
      Date(day: 5, month: 7, year: 1998)], callFamous)
  comparedTest "are those of the original when season tickets are sold":
    compareClubs(stateFolder / "seasons" / "netherlands-belgium-portugal" / "1997-08",
                 [Date(day: 31, month: 8, year: 1997)])
  comparedTest "are those of the original when all plan the next season":
    compareClubs(stateFolder / "seasons" / "france-italy-spain" / "1998-05",
                 [Date(day: 25, month: 5, year: 1998), Date(day: 31, month: 5, year: 1998)])
  comparedTest "bring the news of deadlines, once for each country":
    check compareDeadlines([Date(day: 13, month: 3, year: 1998),
      Date(day: 26, month: 3, year: 1998), Date(day: 27, month: 3, year: 1998),
      Date(day: 28, month: 3, year: 1998), Date(day: 21, month: 5, year: 1998),
      Date(day: 1, month: 1, year: 1998), Date(day: 30, month: 1, year: 1998)]) == 5

suite "deadlines for transfers":
  test "tell when clubs may change players again, unless the original's bug is kept":
    let player = restoreFrom(seasonFolder / "1998-05", originalOnly)
    var game = player.computer.memory.readGame
    player.close
    for (country, day, month, before) in [(england, 21, 5, none(DeadlineNews)),
                                          (spain, 21, 5, none(DeadlineNews)),
                                          (spain, 1, 1, some(reopened))]:
      game.today = some(Date(day: day, month: month, year: 1998))
      let nation = game.leagues[country].nations[0]
      check game.findDeadlineNews(nation) == some(reopened)
      check game.findDeadlineNews(nation, forgetsReopening = true) == before
