## Matches that are arranged in a world and in the original: so many for a few teams that they get
## in each other's way. They have the same days and grounds, and people are told the same.

import std/[options, os, sequtils]
import known_runs, other_seasons, states, suites, world_days
import host/[computer, processor]
import play/competitions/[match_results, organizer]
import play/matches/arranging
import original_saves/original_memory
import sim/[random, teams]
import sim/competitions/fixtures
import sim/games except Player

const
  arrangeAt = 0x411B8'u32
  reasonAt = 0x4F00000'u32 ## The original has nothing there.
  reasons = ["", "", "It is raining."]
  matches = 160
  fewTeams = 12
  lastMonth = 6 ## The original has wrong weekdays after the season, when there is no match.

type Teams = array[bool, seq[ClubId]] ## clubs, and countries

func oneOf[T](chance: var Random; choices: openArray[T]): T = choices[chance.below(choices.len)]

proc pickTeams(chance: var Random; game: Game; isNational: bool): seq[ClubId] =
  ## Some real teams, first those that people lead.
  result = if isNational: @[] else: toSeq(game.clubs.ids).filterIt(game.isLedByHuman(it))
  while result.len < fewTeams:
    let id = ClubId(chance.below(game.clubs.len))
    if game.isReal(id) and game.isNational(id) == isNational and id notin result: result.add id

func listRounds(game: Game; competition: CompetitionId): seq[int] =
  ## Those that are still to come.
  let today = game.today.get
  result = @[]
  for number, round in game.competitions[competition].rounds:
    if round.leg != secondLeg and round.date.isSome and today < round.date.get and
        round.date.get.month != lastMonth: result.add number

proc draw(chance: var Random; game: Game; teams: Teams; number: int): Arrangement =
  ## Any two teams in any round. Every tenth match should be today, for which it is too late.
  let playable = toSeq(game.competitions.ids).filterIt(game.listRounds(it).len > 0)
  let id = chance.oneOf(playable)
  template competition: untyped = game.competitions[id]
  let round = chance.oneOf(game.listRounds(id))
  let some = teams[competition.kind == international]
  let home = chance.below(some.len)
  let away = (home + 1 + chance.below(some.len - 1)) mod some.len
  result = Arrangement(proposal: Proposal(competition: id, round: round,
                                          teams: [some[home], some[away]]),
                       start: competition.rounds[round].date.get, reason: chance.oneOf(reasons))
  if number mod 10 == 0: result.start = game.today.get
  elif competition.kind == league and chance.below(2) == 0:
    (result.direction, result.limit) = (backward, game.today)

proc arrange(memory: OriginalMemory; computer: Computer; wish: Arrangement) =
  ## Ask the original for the match.
  let (limit, proposal) = (wish.limit.get(Date()), wish.proposal)
  memory.writeBytes(reasonAt, wish.reason & "\0")
  discard computer.call(
    arrangeAt, {eax: wish.start.day, edx: wish.start.month, ebx: wish.start.year - firstYear,
                ecx: limit.day},
    [limit.month, int(proposal.competition), proposal.round, int(proposal.teams[homeSide]),
     int(proposal.teams[awaySide]), (if wish.direction == backward: -1 else: 1), int(reasonAt)])

proc arrangeMany(path: string) =
  let days = newWorldDays(path, hearNews)
  let doors = days.newPhotoDoors
  let organizer = days.world.newOrganizer(days.display, doors, pageBugs)
  doors.connectPrizes(days.display, organizer)
  var chance = Random(state: 2)
  let teams = [chance.pickTeams(days.world.game, false), chance.pickTeams(days.world.game, true)]
  var pagesRead = 0
  for number in 1 .. matches:
    let wish = chance.draw(days.world.game, teams, number)
    pagesRead += days.doStep("match " & $number & ", " & $wish,
      hosted = proc () = days.hosted.memory.arrange(days.hosted, wish),
      own = proc () = organizer.planner.arrange(days.display, wish))
  check pagesRead > 0
  days.compareWorlds("all matches")
  days.close

suite "arranging matches in a world":
  comparedTest "finds the same days and grounds from August on, and tells the same":
    arrangeMany(seasonFolder / "1997-08")
  comparedTest "finds them from February on":
    arrangeMany(seasonFolder / "1998-02")
