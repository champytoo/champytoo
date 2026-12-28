## What a board tells its manager, by the port's rules against the original's.

import std/options
import host/[board_comments_bridge, computer, fraction_calls, layout, processor]
import original_saves/[game_reader, original_memory]
import sim/games except Player
import countries, pairs, player, suites, states, walks

type Comment = tuple[listing: Address, number: int, words: string, rest: seq[int]]
  ## A routine that comments something, and what it is told.

const wordsAt = 0x3000'u32 ## for a text that is handed over

proc isTold(player: Player; team: ClubId; comment: Comment) =
  let answer = new Answer
  player.answer = answer
  player.perform(proc () =
    player.computer.memory.writeBytes(wordsAt, comment.words & "\0")
    answer[] = some(player.computer.call(comment.listing, {
      eax: int(team), edx: comment.number, ebx: int(wordsAt)}, comment.rest)))

proc compare(comments: seq[Comment]; teams: seq[ClubId]): int =
  ## Let boards comment all of that. Returns how many comments there were to read.
  var pair = newPair(mainMenu, leadCountry)
  pair.ignoresAnswers = true
  result = 0
  for i in 0 ..< comments.len * teams.len:
    let (comment, team) = (comments[i div teams.len], teams[i mod teams.len])
    let where = $comment
    if pair.act(where, proc (player: Player) = player.isTold(team, comment)).isNone:
      inc result
      pair.press(doneControl, where)
  pair.compareEverything(pointerScratch & @[(wordsAt.toListed, 100)])

suite "what boards say":
  let england = restore(mainMenu).computer.memory.readGame.findCountry
  let teams = @[arsenal, england, chelsea] # a person leads the first two

  test "is as in the original about results and events":
    var comments: seq[Comment]
    for change in [-601, -600, -401, -400, -201, -200, 0, 199, 200, 399, 400, 599, 600]:
      comments.add (resultAt, change, "3-1 win over Leeds", @[])
    for change in [-2501, -2500, -1001, -1000, -501, -500, 499, 500, 999, 1000, 2499, 2500]:
      comments.add (eventAt, change, "winning the League", @[])
    check comments.compare(teams) == 2 * (10 + 10)

  test "is as in the original about the table":
    var comments: seq[Comment]
    for confidence in [2499, 2500, 3499, 3500, 4499, 4500, 5499, 5500, 6499, 6500, 7499, 7500, 8499,
                       8500]:
      comments.add (positionAt, confidence, "", @[])
    check comments.compare(@[arsenal, chelsea]) == 12

  test "is as in the original about money, seats and retiring":
    var comments: seq[Comment] = @[(retirementAt, 0, "", @[])]
    for amount in [2000.0, 250_000, 1_200_000]: # as the original has rounded them before
      comments.add (giftAt, 0, "", @(amount.halves))
      comments.add (newSeatsAt, 0, "", @(amount.halves) & @[1200, 40_500])
    check comments.compare(@[arsenal, chelsea]) == 2 + 6
