## How the comments on a match are chosen, by the port alone.
## Needs nothing of the original.

import std/options
import io/comments_file
import play/matches/match_show
import sim/random
import sim/matches/contests
import ui/comments
import suites

func countDraws(first, last: Random): int =
  ## How many numbers were drawn between these.
  const most = 10_000
  var random = first
  result = 0
  while random != last and result < most:
    discard random.below(1)
    inc result

proc drawFor(lines: seq[CommentLine]; number: int): int =
  ## How many numbers it takes to choose a line of the match with its own numbers.
  let show = MatchShow(lines: lines, changesMatch: true)
  let first = Random(state: 1)
  var random = first
  show.say(Match(), some(Comment(number: number)), random)
  countDraws(first, random)

suite "the choice of a comment":
  let lines = @[CommentLine(number: 5, text: "Kick Off")]

  test "takes a line that fits":
    check lines.drawFor(5) == 1

  test "is given up after very many lines that do not fit":
    # With one of 682 lines this happened to Colchester against Peterborough: the original went on
    # with the match after 8002 numbers.
    check lines.drawFor(6) == 8002

  test "needs lines":
    check drawFor(@[], 5) == 0
