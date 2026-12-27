## The crowd of a match and what the match leaves, by the port's rules in the place of the
## original's.

import std/options
import ../sim/[after_match, club_records, contests, crowds, importance, left_out, tables,
               team_spirit]
import computer, live_game, live_match, live_random, live_records, live_tables, match_stage,
       processor, stand_ins

const
  findImportanceAt = 0x74DF0'u32
  fillGroundAt = 0x59B40'u32
  settleAt = 0x1F1AC'u32 ## for those who played
  sitOutAt = 0x205AC'u32 ## for the others

proc findImportance(computer: Computer; stage: MatchStage; side: MatchSide): int =
  ## How important the match is for a side.
  var contest = Contest(stage: stage)
  stage.read(contest)
  let competition = contest.match.competition.get
  let hasTable = contest.match.rules.isOfLeague and
    contest.game.competitions[competition].groups > 0
  let table = if hasTable:
                computer.memory.readTableOf(competition, contest.team(side).club.get)
              else: none(LeagueTable)
  contest.findImportance(side, table)

proc fillGround(computer: Computer; stage: MatchStage) =
  ## Let the crowd come and pay.
  let memory = computer.memory
  var contest = Contest(stage: stage)
  stage.read(contest)
  contest.fillGround
  contest.takeMoney
  contest.countMatch
  memory.writeMatch(contest.match)
  for side in MatchSide: memory.writeClub(contest.team(side).club.get, contest.clubOf(side))
  memory.writeRandom(contest.random)
  let home = contest.team(homeSide).club.get
  if contest.game.isAtHome(home, contest.match.venue):
    var crowds = memory.readCrowds(home)
    crowds.noteCrowd(contest)
    memory.writeCrowds(home, crowds)

proc settle(computer: Computer; stage: MatchStage) =
  ## Let the match count for those who took part.
  let memory = computer.memory
  var contest = Contest(stage: stage)
  stage.read(contest)
  stage.readPlayers(contest, contest.listWearers)
  var backgrounds = memory.readBackgrounds(contest)
  var books: RecordBooks
  for side, book in books.mpairs: book = memory.readBook(contest.team(side).club.get)
  contest.settle(backgrounds, books)
  for id in contest.listWearers: memory.writePlayer(id, contest.game.players[id])
  memory.writeBackgrounds(contest, backgrounds)
  for side, book in books:
    let club = contest.team(side).club.get
    memory.writeClub(club, contest.clubOf(side))
    computer.writeBook(club, book)
  memory.writeRandom(contest.random)

proc sitOut(computer: Computer; stage: MatchStage) =
  ## Let it pass for everybody else.
  let memory = computer.memory
  var contest = Contest(stage: stage)
  stage.read(contest)
  for side in MatchSide:
    let members = memory.listMembers(contest, side)
    stage.readPlayers(contest, members)
    for id in members:
      var habits = memory.readHabits(id)
      contest.sitOut(side, id, habits)
      memory.writePlayer(id, contest.game.players[id])
      memory.writeHabits(id, habits)
  memory.writeRandom(contest.random)

proc settleMatches*(computer: Computer) =
  ## Take over all of this from now on.
  let stage = MatchStage()
  stage.attach(computer)
  computer.standInFor(findImportanceAt, proc (computer: Computer; registers: Registers): int32 =
    let side = if (registers[eax] and 0xFF) == 0: homeSide else: awaySide
    int32(computer.findImportance(stage, side)))
  computer.standInFor(fillGroundAt, proc (computer: Computer; registers: Registers): int32 =
    computer.fillGround(stage))
  computer.standInFor(settleAt, proc (computer: Computer; registers: Registers): int32 =
    computer.settle(stage))
  computer.standInFor(sitOutAt, proc (computer: Computer; registers: Registers): int32 =
    computer.sitOut(stage))
