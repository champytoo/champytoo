## The port's search for players, and the shortlist, against the original's.

import std/[options, os, sequtils]
import host/[computer, processor, search_bridge]
import mode/[player_finder, scouting]
import original_saves/[addresses, game_reader, original_memory]
import sim/games except Player
import sim/search
import ui/search
import known_runs, pairs, player, search_walks, states, suites

type FreeForAll = ref object of Scouting
  ## Nobody costs anything.

const
  laterMonth = seasonFolder / "1997-10"
  englandAt = 0xA3AF70'u32.listed

method estimateValue(scouting: FreeForAll; player: PlayerId): float = 0

proc begin(pair: Pair; team: int; isShortlist = false; where = "opening") =
  pair.begin(showSearchAt, {eax: team, edx: ord(isShortlist)}, where)

proc openPage[T: State | string](snapshot: T; team = arsenal; isShortlist = false;
                                 prepare = waitForPlayer): Pair =
  ## The page of a team in both.
  result = newPair(snapshot, prepare)
  result.ignoresAnswers = true
  result.begin(team, isShortlist)

proc finish(pair: Pair) =
  ## Leave the page, and compare all memory.
  require pair.press(doneControl, "leaving").isSome
  pair.compareEverything

proc showShortlist(player: Player) =
  player.computer.memory.fillShortlist
  player.perform(proc () = player.computer.call(showSearchAt, {eax: arsenal, edx: 1}))

proc check(pair: Pair; walk: proc (pair: Pair)) =
  walk(pair)
  pair.finish

suite "the search for players":
  comparedTest "finds the original's players for each answer":
    for questions in [statusQuestion .. valueQuestion, placeQuestion .. orderQuestion]:
      openPage(matchDay).check(proc (pair: Pair) = pair.tryAnswers(questions))

  comparedTest "finds the original's players by words":
    for words in ["ar", "A.SH", "adams t", "wright,i", "ian wr"]:
      openPage(matchDay).check(proc (pair: Pair) = pair.tryWords(words))

  comparedTest "has the original's scouts, skills and ways to other pages":
    openPage(matchDay).check(tryScouts)
    openPage(matchDay).check(tryWays)
    openPage(matchDay).check(tryClub)
    openPage(matchDay).check(proc (pair: Pair) =
      pair.trySkills
      require pair.press(doneControl, "leaving").isSome
      pair.begin(arsenal, where = "remembered")
      pair.trySkillsAgain)

  comparedTest "is the original's for a national team and for the shortlist":
    # A national team has no money and no scouts, and looks for players of its country.
    let england = restore(matchDay).computer.memory.read(englandAt, int16)
    openPage(matchDay, team = int(england)).check(proc (pair: Pair) = pair.tryPlaces("England"))
    openPage(matchDay, isShortlist = true, prepare = fillShortlist).check(proc (pair: Pair) =
      pair.tryClub
      pair.tryShortlist)

  comparedTest "is the original's later in the season":
    if not fileExists(laterMonth): skip()
    else:
      for question in [orderQuestion, placeQuestion, availabilityQuestion]:
        openPage(laterMonth).check(proc (pair: Pair) = pair.tryAnswers(question .. question))

  test "asks about removing after another page too":
    # The original forgets it then, and opens the player's page.
    let player = restore(matchDay)
    player.showShortlist
    for number in [removeTarget, skillsTarget, doneControl, firstPlayerTarget]: player.press(number)
    check player.controlNumbers == [no, yes]

  test "finds the ages on the button":
    # The original's are wrong for most of them.
    let game = restore(matchDay).computer.memory.readGame
    for (age, youngest, oldest) in [(from15To19, 15, 19), (from15To24, 15, 24),
                                    (from20To29, 20, 29), (from25To29, 25, 29)]:
      var criteria = usualCriteria(anywhere)
      criteria.age = age
      var found = Search(team: ClubId(arsenal), criteria: criteria).find(FreeForAll(), game)
      let ages = found.list(0, found.len).mapIt(game.players[it].age(game.today.get))
      check ages.allIt(it in youngest .. oldest)
      check oldest in ages and youngest + 1 in ages
