## Clicking through the search for players and the shortlist, on two pages that are compared.

import host/[computer, controls, guest_memory, layout, processor]
import sim/search_criteria
import ui/search
import pairs, player

const
  yes* = 1
  no* = 0
  arsenal* = 592
  offMiddle = 15 ## to click on one half of a button
  clicksThroughPages = 3 ## which can be too many
  scoutCount = 5
  limitTargets = 1 .. 76
  nobodyLeavesAt = 0xA44965'u32.listed ## or pages without a manager close by themselves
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
  # The original asks once more about each player whom his club keeps, and does not mind what it
  # hears then.
  asksAgainAt = 0x90E06'u32
  isLeftOutAt = 0x911CF'u32

proc askOnce*(computer: Computer) =
  ## Let the original draw no numbers in vain when it looks for players who are available.
  computer.onReaching(asksAgainAt, proc (computer: Computer) =
    computer.processor[eip] = isLeftOutAt.listed)

proc waitForPlayer*(memory: GuestMemory) = memory.write(nobodyLeavesAt, 1'u8)

proc addBid(memory: GuestMemory; player: int) =
  ## Let Arsenal have made an offer for a player.
  let count = memory.read(bidCountAt, int16)
  let start = bidsAt + uint32(count * bidSize)
  memory.write(start, int16(player))
  memory.write(start + bidderAt, int16(arsenal))
  memory.write(start + bidderCountAt, 1'u8)
  memory.write(bidCountAt, count + 1)

proc fillShortlist*(memory: GuestMemory) =
  ## Put players from everywhere on Arsenal's shortlist, one of them with an offer.
  memory.waitForPlayer
  memory.addBid(firstListed + listedStep)
  for i in 0 ..< shortlistCount:
    memory.write(clubsAt + uint32(arsenal * clubSize + shortlistAt + i * shortlistStep),
                 int16(firstListed + i * listedStep))

func target(question: Question): int = firstQuestionTarget + ord(question)

proc turn(pair: Pair; question: Question; step: int; where: string) =
  ## Click on the right half of a button, or with a step of -1 on the left one.
  pair.act(where & ", " & $question, proc (player: Player) =
    let (x, y) = player.computer.memory.readControl(question.target).middle
    player.click(x + step * offMiddle, y))

proc typeWords(pair: Pair; words: string) =
  pair.act("words " & words, proc (player: Player) = player.typeText(words))

proc turnPages*(pair: Pair; where: string) =
  ## Through the pages of a list, and back.
  for i in 1 .. clicksThroughPages: pair.press(nextTarget, where & ", next " & $i)
  for i in 1 .. clicksThroughPages: pair.press(previousTarget, where & ", previous " & $i)

proc tryAnswers*(pair: Pair; questions: Slice[Question]) =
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

proc tryScouts*(pair: Pair) =
  ## Each scout's advice, and another scout in his place, or not.
  for i in 1 .. scoutCount:
    let where = "scout from the last " & $i
    pair.turn(placeQuestion, -1, where)
    pair.press(searchTarget, where & ", search")
    pair.press(appointTarget, where & ", appoint")
    pair.press(yes, where & ", yes")
    pair.press(doneControl, where & ", appointed")
    pair.turnPages(where)
  pair.press(appointTarget, "appoint")
  pair.press(no, "appoint, no")

proc tryWords*(pair: Pair; words: string) =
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

proc tryWays*(pair: Pair) =
  ## The pages of players, and back.
  for number in [firstPlayerTarget, firstPlayerTarget + playersPerPage - 1]:
    pair.press(number, "opens " & $number)
    pair.press(doneControl, "back from " & $number)

proc tryClub*(pair: Pair) =
  ## The page of a club, and back.
  pair.press(firstClubTarget, "opens a club")
  pair.press(doneControl, "back from a club")

proc tryShortlist*(pair: Pair) =
  ## The shortlist, and to take players off it.
  for number in [firstPlayerTarget, doneControl, removeTarget, removeTarget]:
    pair.press(number, "shortlist " & $number)
  for answer in [yes, no, yes]:
    for number in [removeTarget, firstPlayerTarget + 2, answer]:
      pair.press(number, "removing " & $number)
    if answer == yes: pair.press(doneControl, "removed")
  pair.press(resetTarget, "shortlist, reset")
  pair.press(searchTarget, "shortlist, search")

proc trySkills*(pair: Pair) =
  ## The page of the limits, and what is found within them. The search is remembered for later.
  pair.press(skillsTarget, "skills")
  for number in limitTargets: pair.press(number, "limit " & $number)
  for (number, count) in [(2, 8), (1, 1), (44, 12), (43, 1), (42, 20), (41, 22), (31, 5), (59, 9)]:
    for i in 1 .. count: pair.press(number, "limit " & $number & ", " & $i)
  pair.press(doneControl, "skills, done")
  pair.press(searchTarget, "search within limits")
  pair.turnPages("within limits")
  pair.turn(positionQuestion, 1, "within limits")

proc trySkillsAgain*(pair: Pair) =
  ## What was looked for last, when the page is opened once more.
  pair.press(resetTarget, "remembered, reset")
  pair.press(searchTarget, "remembered, search")
  for number in [skillsTarget, 2, 0, doneControl]: pair.press(number, "skills again " & $number)

proc tryPlaces*(pair: Pair; who: string) =
  ## Look in each place.
  pair.turnPages(who)
  for place in WantedPlace:
    pair.turn(placeQuestion, 1, who & " " & $place)
    pair.press(searchTarget, who & ", search " & $place)
  pair.press(resetTarget, who & ", reset")
