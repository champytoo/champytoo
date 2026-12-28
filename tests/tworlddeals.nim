## Clubs that look for players, and talks about players, in a world and in the original.

import std/[options, os, sequtils, strutils]
import dealings, hard_deals, known_runs, pairs, random_deals, reader_display, states, suites,
    world_days
import host/computer
import offices/[own_club_days, own_people, own_transfer_office]
import original_saves/[addresses, original_memory]
import world/worlds
from player import doneControl
from ui/letters import yesTarget
from ui/page import textStroke
from search_walks import waitForPlayer
from walks import arsenal, barcelona

const
  goShopping = 0x7BB28'u32
  daysPlayedAt = 0xA3AF7A'u32.listed
  daysPerTurn = 5
  realDays = 4 .. 8

proc countDay(days: WorldDays) =
  ## Another day has gone by since the game began.
  let count = days.world.game.daysPlayed + 1
  days.world.game.daysPlayed = count
  if not isAlone(): days.hosted.memory.write(daysPlayedAt, int16(count))

proc letClubsShop(dealing: Dealing; day: int) =
  let (days, people, computer) = (dealing.days, dealing.people, dealing.days.hosted)
  days.countDay
  days.doStep("day " & $day & ", shopping", seed = some(day),
    hosted = proc () = discard computer.call(goShopping, noRegisters),
    own = proc () =
      people.tellDeadlines
      people.letClubsShop)

proc passDays(dealing: Dealing; days: Slice[int]; where: string) =
  ## Let the clubs look for players and all talks go on.
  for day in days:
    dealing.days.goTo(day)
    dealing.letClubsShop(day)
    dealing.goOnWithTalks(day)
  dealing.finish(where)

proc compareTalks(prepare: proc (memory: OriginalMemory); seed: int) =
  ## A day on which only what was agreed on goes on.
  let dealing = newDealing(prepare)
  dealing.goOnWithTalks(seed)
  dealing.finish("turn " & $seed)

proc askAboutFree(mistakes: set[YearMistake]): string =
  ## What a manager is told about a player who comes from Barcelona without a fee.
  let world = readWorld(agreeOnTransfer("Ciric", barcelona, 0, isForced = true))
  let reader = newReader([yesTarget, doneControl])
  world.newPeople(reader, mistakes).letTalksGoOn
  result = ""
  for page in reader.seen:
    result.add page.strokes.filterIt(it.kind == textStroke).mapIt(it.text).join(" ")

suite "the talks of a world":
  comparedTest "are those of the original with all kinds of deals":
    for seed in 0 .. 13:
      let dealing = newDealing(openMarket(seed, 25))
      for day in 1 .. daysPerTurn:
        dealing.days.goTo(20 + (seed + day) mod 7)
        dealing.goOnWithTalks(100 * seed + day)
      dealing.finish("seed " & $seed)

  comparedTest "are those of the original while clubs look for more players":
    for seed in 0 .. 2: newDealing(openMarket(seed, 25)).passDays(21 .. 23, "seed " & $seed)

  comparedTest "are those of the original when a club has spent its money":
    newDealing(spendMoney).passDays(21 .. 21, "the money")

  comparedTest "have to end when the last day has come for one of the clubs":
    for turn, club in [arsenal, barcelona]: compareTalks(openLastDay(club, turn), turn)

  comparedTest "depend on what the boards think of the price":
    for turn in 0 .. 5: compareTalks(openPricey(turn), turn)

  comparedTest "let a club pay with players when it raises its bid":
    for turn in 0 .. 2: compareTalks(openSwaps(turn), turn)

  comparedTest "end with the club that the player likes most":
    for turn in 0 .. 2: compareTalks(openContest(turn), turn)

  comparedTest "let a manager look at a player before the last word":
    const (yes, factfile) = (1, 2)
    let dealing = newDealing(agreeOnTransfer("Hanmer", otherClub, 500_000))
    dealing.goOnWithTalks("the question", proc (pages: Pair) =
      for control in [factfile, doneControl, yes, doneControl]:
        pages.press(control, "control " & $control))
    dealing.finish("the transfer")

  comparedTest "end with somebody who moves by the rules of the Bosman case":
    compareTalks(agreeOnTransfer("Ciric", barcelona, 0, isForced = true), seed = 1)

  test "say who that is, which the original left out":
    check "agreed" notin {cutBosmanNews}.askAboutFree
    check "agreed" in {}.askAboutFree

  for month in ["1997-08", "1997-11", "1998-03", "1998-06"]:
    comparedTest "go on in a real season, " & month:
      let path = seasonFolder / month
      if not fileExists(path): skip()
      else:
        newDealing(proc (memory: OriginalMemory) =
          memory.waitForPlayer
          if month == "1998-03": memory.letLastDayCome, path).passDays(realDays, month)

  comparedTest "go on elsewhere when nobody plays":
    newDealing(path = stateFolder / "seasons" / "france-italy-spain" / "1997-08").passDays(
      realDays, "elsewhere")
