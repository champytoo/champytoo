## What a match does to the clubs and the players in the original's memory, by the port's rules.

import std/options
import ../sim/[after_match, club_records, contests, crowds, importance, left_out, tables,
               team_spirit]
import computer, live_game, live_records, live_tables, match_stage

proc weighMatch*(computer: Computer; contest: var Contest) =
  ## Work out how important the match is for both sides.
  let competition = contest.match.competition.get
  let hasTable = contest.match.rules.isInGroups and
    contest.game.competitions[competition].groups > 0
  for side in MatchSide:
    let table = if hasTable:
                  computer.memory.readTableOf(competition, contest.team(side).club.get)
                else: none(LeagueTable)
    contest.team(side).importance = contest.findImportance(side, table)

proc fillGround*(computer: Computer; contest: var Contest) =
  ## Let the crowd come and pay.
  contest.fillGround
  contest.takeMoney
  contest.countMatch
  let home = contest.team(homeSide).club.get
  if contest.game.isAtHome(home, contest.match.venue):
    var crowds = computer.memory.readCrowds(home)
    crowds.noteCrowd(contest)
    computer.memory.writeCrowds(home, crowds)

proc settle*(computer: Computer; stage: MatchStage; contest: var Contest) =
  ## Let the match count for those who took part.
  let memory = computer.memory
  let wearers = contest.listWearers
  stage.readPlayers(contest, wearers)
  var backgrounds = memory.readBackgrounds(contest)
  var books: RecordBooks
  for side, book in books.mpairs: book = memory.readBook(contest.team(side).club.get)
  contest.settle(backgrounds, books)
  for id in wearers: memory.writePlayer(id, contest.game.players[id])
  memory.writeBackgrounds(contest, backgrounds)
  for side, book in books:
    let club = contest.team(side).club.get
    memory.writeClub(club, contest.clubOf(side))
    computer.writeBook(club, book)

proc sitOut*(computer: Computer; stage: MatchStage; contest: var Contest) =
  ## Let it pass for everybody else.
  let memory = computer.memory
  for side in MatchSide:
    let members = memory.listMembers(contest, side)
    stage.readPlayers(contest, members)
    for id in members:
      var habits = memory.readHabits(id)
      contest.sitOut(side, id, habits)
      memory.writePlayer(id, contest.game.players[id])
      memory.writeHabits(id, habits)
