## The port's search for players, and the shortlist, against the original's.

import std/[options, os, sequtils, unittest]
import host/[computer, controls, guest_memory, layout, live_game, processor, search_bridge]
import mode/[player_finder, scouting]
import sim/games except Player
import sim/search
import ui/search
import pairs, player, states

type FreeForAll = ref object of Scouting
  ## Nobody costs anything.

const
  laterMonth = seasonFolder / "1997-10"
  agree = 1
  refuse = 0
  arsenal = 592
  offMiddle = 15 ## to click on one half of a button
  clicksThroughPages = 3 ## which can be too many
  scoutCount = 5
  limitTargets = 1 .. 76
  nobodyLeavesAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
  englandAt = 0xA3AF70'u32.listed
  clubsAt = 0x585260'u32.listed
  clubSize = 0x5BA
  shortlistAt = 0x179
  shortlistStep = 5
  shortlistCount = 16
  firstListed = 100 ## a player on the shortlist, and how far apart the others are
  listedStep = 601
  # Offers for players: how many have one, and for each the player, who offers, and how many do.
  bidCountAt = 0xA3AF24'u32.listed
  bidsAt = 0xA08168'u32.listed
  bidSize = 0x341
  bidderAt = 7
  bidderCountAt = 0x340

method estimateValue(scouting: FreeForAll; player: PlayerId): float = 0

proc waitForPlayer(memory: GuestMemory) = memory.write(nobodyLeavesAt, 1'u8)

proc addBid(memory: GuestMemory; player: int) =
  ## Let Arsenal have made an offer for a player.
  let count = memory.read(bidCountAt, int16)
  let start = bidsAt + uint32(count * bidSize)
  memory.write(start, int16(player))
  memory.write(start + bidderAt, int16(arsenal))
  memory.write(start + bidderCountAt, 1'u8)
  memory.write(bidCountAt, count + 1)

proc fillShortlist(memory: GuestMemory) =
  ## Put players from everywhere on Arsenal's shortlist, one of them with an offer.
  memory.waitForPlayer
  memory.addBid(firstListed + listedStep)
  for i in 0 ..< shortlistCount:
    memory.write(clubsAt + uint32(arsenal * clubSize + shortlistAt + i * shortlistStep),
                 int16(firstListed + i * listedStep))

func target(question: Question): int = firstQuestionTarget + ord(question)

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

proc turn(pair: Pair; question: Question; step: int; where: string) =
  ## Click on the right half of a button, or with a step of -1 on the left one.
  pair.act(where & ", " & $question, proc (player: Player) =
    let (x, y) = player.computer.memory.readControl(question.target).middle
    player.click(x + step * offMiddle, y))

proc typeWords(pair: Pair; words: string) =
  pair.act("words " & words, proc (player: Player) = player.typeText(words))

proc turnPages(pair: Pair; where: string) =
  ## Through the pages of a list, and back.
  for i in 1 .. clicksThroughPages: pair.press(nextTarget, where & ", next " & $i)
  for i in 1 .. clicksThroughPages: pair.press(previousTarget, where & ", previous " & $i)

proc checkAnswers(pair: Pair; questions: Slice[Question]) =
  ## Each answer to these questions, with what it finds.
  const answerCounts: array[statusQuestion .. orderQuestion, int] = [6, 5, 4, 6, 10, 12, 2, 2, 6]
  for question in questions:
    for i in 1 .. answerCounts[question]:
      let where = $question & " " & $i
      pair.turn(question, 1, where)
      pair.press(searchTarget, where & ", search")
      if question == orderQuestion: pair.turnPages(where)
    pair.turnPages($question)
    pair.turn(question, -1, "back")
    pair.turn(question, 1, "usual again")
  pair.press(resetTarget, "reset")
  pair.press(searchTarget, "search after reset")
  pair.finish

proc checkScouts(pair: Pair) =
  ## Each scout's advice, and another scout in his place, or not.
  for i in 1 .. scoutCount:
    let where = "scout from the last " & $i
    pair.turn(placeQuestion, -1, where)
    pair.press(searchTarget, where & ", search")
    pair.press(appointTarget, where & ", appoint")
    pair.press(agree, where & ", yes")
    pair.press(doneControl, where & ", appointed")
    pair.turnPages(where)
  pair.press(appointTarget, "appoint")
  pair.press(refuse, "appoint, no")
  pair.finish

proc checkWords(pair: Pair; words: string) =
  ## A search for a text, what follows it, and leaving the page after it.
  pair.turn(wordsQuestion, 1, words)
  pair.typeWords(words)
  pair.turnPages(words)
  pair.turn(ageQuestion, 1, words)
  pair.press(searchTarget, words & ", of an age")
  pair.turn(wordsQuestion, 1, words & ", off")
  pair.press(searchTarget, words & ", without words")
  pair.turn(wordsQuestion, 1, words & ", again")
  pair.typeWords(words)
  pair.finish

proc checkSkills(pair: Pair) =
  ## The page of the limits, and what is found within them. The search is remembered for later.
  pair.press(skillsTarget, "skills")
  for number in limitTargets: pair.press(number, "limit " & $number)
  for (number, count) in [(2, 8), (1, 1), (44, 12), (43, 1), (42, 20), (41, 22), (31, 5), (59, 9)]:
    for i in 1 .. count: pair.press(number, "limit " & $number & ", " & $i)
  pair.press(doneControl, "skills, done")
  pair.press(searchTarget, "search within limits")
  pair.turnPages("within limits")
  pair.turn(positionQuestion, 1, "within limits")
  require pair.press(doneControl, "leaving").isSome
  pair.begin(arsenal, where = "remembered")
  pair.press(resetTarget, "remembered, reset")
  pair.press(searchTarget, "remembered, search")
  for number in [skillsTarget, 2, 0, doneControl]: pair.press(number, "skills again " & $number)
  pair.finish

proc checkWays(pair: Pair) =
  ## The pages of a player and of a club, and back.
  for number in [firstPlayerTarget, firstPlayerTarget + playersPerPage - 1, firstClubTarget]:
    pair.press(number, "opens " & $number)
    pair.press(doneControl, "back from " & $number)
  pair.finish

proc checkShortlist(pair: Pair) =
  ## The shortlist, and to take players off it.
  for number in [firstPlayerTarget, doneControl, firstClubTarget, doneControl, removeTarget,
                 removeTarget]:
    pair.press(number, "shortlist " & $number)
  for answer in [agree, refuse, agree]:
    for number in [removeTarget, firstPlayerTarget + 2, answer]:
      pair.press(number, "removing " & $number)
    if answer == agree: pair.press(doneControl, "removed")
  pair.press(resetTarget, "shortlist, reset")
  pair.press(searchTarget, "shortlist, search")
  pair.finish

proc checkNational() =
  ## A national team, which has no money and no scouts, and looks for players of its country.
  let england = restore(matchDay).computer.memory.read(englandAt, int16)
  let pair = openPage(matchDay, team = int(england))
  pair.turnPages("England")
  for place in WantedPlace:
    pair.turn(placeQuestion, 1, "England " & $place)
    pair.press(searchTarget, "England, search " & $place)
  pair.press(resetTarget, "England, reset")
  pair.finish

proc showShortlist(player: Player) =
  player.computer.memory.fillShortlist
  player.perform(proc () = player.computer.call(showSearchAt, {eax: arsenal, edx: 1}))

suite "the search for players":
  test "finds the original's players for each answer":
    openPage(matchDay).checkAnswers(statusQuestion .. valueQuestion)
    openPage(matchDay).checkAnswers(placeQuestion .. orderQuestion)

  test "finds the original's players by words":
    for words in ["ar", "A.SH", "adams t", "wright,i", "ian wr"]:
      openPage(matchDay).checkWords(words)

  test "has the original's scouts, skills and ways to other pages":
    openPage(matchDay).checkScouts
    openPage(matchDay).checkSkills
    openPage(matchDay).checkWays

  test "is the original's for a national team and for the shortlist":
    checkNational()
    openPage(matchDay, isShortlist = true, prepare = fillShortlist).checkShortlist

  test "is the original's later in the season":
    if not fileExists(laterMonth): skip()
    else:
      openPage(laterMonth).checkAnswers(orderQuestion .. orderQuestion)
      openPage(laterMonth).checkAnswers(placeQuestion .. placeQuestion)

  test "asks about removing after another page too":
    # The original forgets it then, and opens the player's page.
    let player = restore(matchDay)
    player.showShortlist
    for number in [removeTarget, skillsTarget, doneControl, firstPlayerTarget]: player.press(number)
    check player.controlNumbers == [refuse, agree]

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
