## Do behind the port's pages of a match what only the original can do so far.

import std/options
import mode/backstage
import original_saves/[match_reports, original_memory]
import sim/[chosen_teams, contests]
import computer, fixture_list, layout, live_game, live_match, live_random, match_stage, processor

type OriginalBackstage = ref object of Backstage
  computer: Computer

const
  rulesPage = 0x43A68'u32
  rateMatch = 0x1E6B0'u32 ## with those bugs that are kept
  reportPage = 0x20868'u32
  playAnotherMatch = 0x53520'u32
  squadPage = 0x76154'u32

proc newBackstage*(computer: Computer): Backstage = OriginalBackstage(computer: computer)

method readGame(backstage: OriginalBackstage; team: ClubId): Game =
  result = backstage.computer.memory.readGame
  backstage.computer.memory.addMadeUpPlayers(result, team)

method readMatch(backstage: OriginalBackstage): Match = backstage.computer.memory.readMatch

method readReport(backstage: OriginalBackstage): MatchReport =
  backstage.computer.memory.readReport

proc changeContest(backstage: OriginalBackstage; change: proc (contest: var Contest) {.gcsafe.}) =
  ## Let a rule change the match that is played.
  let stage = MatchStage()
  stage.attach(backstage.computer)
  var contest = Contest(stage: stage)
  stage.read(contest)
  contest.change
  stage.write(contest)

method settleChange(backstage: OriginalBackstage; side: MatchSide): Option[Player] =
  var captain: Option[PlayerId]
  backstage.changeContest(proc (contest: var Contest) =
    captain = contest.ensureCaptain(side)
    contest.judgeChange(side))
  if captain.isSome: some(backstage.computer.memory.readPlayer(captain.get)) else: none(Player)

method ratePlayers(backstage: OriginalBackstage) =
  backstage.computer.call(rateMatch, {eax: ord(false)})

method playAnother(backstage: OriginalBackstage; random: var Random) =
  let computer = backstage.computer
  computer.memory.writeRandom(random)
  computer.call(playAnotherMatch, noRegisters)
  random = computer.memory.readRandom

method openCurrentReport(backstage: OriginalBackstage; title: string) =
  backstage.computer.memory.writeBytes(messagePlace, title & "\0")
  backstage.computer.call(reportPage, {eax: int(messagePlace)})

method storeMatch(backstage: OriginalBackstage; match: Match) =
  backstage.computer.memory.writeMatch(match)

method storeClub(backstage: OriginalBackstage; team: ClubId; club: Club) =
  backstage.computer.memory.writeClub(team, club)

method findNextMatch(backstage: OriginalBackstage; team: ClubId; today: Date): Option[Fixture] =
  backstage.computer.findNextMatch(team, today)

method open(backstage: OriginalBackstage; page: TeamPage; team: ClubId) =
  case page
  of squadOf: backstage.computer.call(squadPage, {eax: int(team)})

method openRules(backstage: OriginalBackstage; fixture: Fixture) =
  backstage.computer.call(rulesPage, {eax: int(fixture.competition), edx: fixture.round})
