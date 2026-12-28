## Do behind the port's pages of a team what only the original can do so far.

import std/options
import ../mode/backstage
import ../original_saves/[guest_memory, layout, live_game, live_match, live_random, match_reports]
import ../sim/[availability, careers, chosen_teams, contests, squads, team_kinds]
import ../ui/notices
from ../ui/player import PlayerAction
import careers_bridge, computer, fixture_list, live_market, match_stage, page_display, photos,
    player_questions, processor

type OriginalBackstage = ref object of Backstage
  computer: Computer
  live: LiveMarket ## for what players think and are worth

const
  competitionPage = 0x2FC94'u32
  rulesPage = 0x43A68'u32
  tablePage = 0x68750'u32
  openCompetitions = 0xA4495E'u32.listed ## how many of their pages are open
  mostCompetitions = 2
  loadReport = 0x3BDF4'u32
  rateMatch = 0x1E6B0'u32 ## with those bugs that are kept
  reportPage = 0x20868'u32
  playAnotherMatch = 0x53520'u32
  chooseManager = 0x4DD34'u32
  jobPage = 0x51C2C'u32
  dealing = 0xA4495D'u32.listed ## whether a page of a deal is open
  chooseTeam = 0x753A0'u32
  onlyClubs = 0
  managePage = 0x7D4A4'u32
  bidPage = 0x7C708'u32
  callUpPage = 0x4D038'u32
  teamPages: array[squadOf .. printoutOf, Address] = [
    0x76154'u32, 0x79174, 0x8FC54, 0x6CBDC, 0x3E224, 0x78940]

proc newBackstage*(computer: Computer): Backstage =
  ## For all pages of one kind; see `followMarket`.
  OriginalBackstage(computer: computer, live: computer.followMarket)

method readGame(backstage: OriginalBackstage; team: ClubId): Game =
  result = backstage.computer.memory.readGame
  backstage.computer.memory.addMadeUpPlayers(result, team)

method readGame(backstage: OriginalBackstage; player: PlayerId): Game =
  result = backstage.computer.memory.readGame
  backstage.computer.memory.addMadeUpPlayer(result, player)

method readCareer(backstage: OriginalBackstage; player: PlayerId): Career =
  backstage.computer.readCareer(player)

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
  if captain.isSome: result = some(backstage.computer.memory.readPlayer(captain.get))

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

method markPlayers(backstage: OriginalBackstage; marked: seq[PlayerId]) =
  backstage.computer.memory.markPlayers(marked)

method choosePhoto(backstage: OriginalBackstage; team: ClubId) =
  ## During a match there is one already.
  let computer = backstage.computer
  if computer.memory.readClub(team).matchPhase == noMatch:
    computer.chooseGround(team)

method readMember(backstage: OriginalBackstage; game: Game; team: ClubId; player: PlayerId;
                  topic: SquadTopic): SquadMember =
  backstage.live.readMember(game, team, player, topic)

method readNews(backstage: OriginalBackstage; team: ClubId; player: PlayerId;
                nextMatch: Option[Fixture]): PlayerNews =
  backstage.live.readNews(team, player, nextMatch)

method readTransferNews(backstage: OriginalBackstage; player: PlayerId): TransferNews =
  backstage.live.readTransferNews(player)

method isUnhappy(backstage: OriginalBackstage; player: PlayerId): bool =
  backstage.live.isUnhappy(player)

method findNextMatch(backstage: OriginalBackstage; team: ClubId; today: Date): Option[Fixture] =
  backstage.computer.findNextMatch(team, today)

method findEarlierMatch(backstage: OriginalBackstage; team: ClubId; date: Date): Option[Fixture] =
  backstage.computer.findEarlierMatch(team, date)

method isCountryPlayingSoon(backstage: OriginalBackstage; team: ClubId; today: Date): bool =
  backstage.computer.isCountryPlayingSoon(team, today)

method listCompetitions(backstage: OriginalBackstage; team: ClubId;
                        withTable: bool): seq[CompetitionId] =
  backstage.computer.listCompetitions(team, withTable)

method canOpenCompetition(backstage: OriginalBackstage): bool =
  backstage.computer.memory.read(openCompetitions, uint8) < mostCompetitions

proc applyForJob(computer: Computer; team: ClubId) =
  ## Let one of the people who play ask the team for the job of its manager.
  if computer.memory.readGame.humans.len == 0:
    computer.showMessage(needsManager)
    return
  let manager = cast[int16](computer.call(chooseManager, noRegisters) and 0xFFFF)
  if manager >= 0: computer.call(jobPage, {eax: int(manager), edx: int(team)})

method canDeal(backstage: OriginalBackstage): bool =
  backstage.computer.memory.read(dealing, uint8) == 0

proc bid(computer: Computer; player: PlayerId) =
  ## Let another club that a person leads make an offer for a player.
  computer.memory.write(textPlace, uint8(ord(humanTeams)))
  let owner = computer.memory.readPlayer(player).club.get
  let team = cast[int16](computer.call(chooseTeam, {eax: int(textPlace), edx: onlyClubs,
                                                    ebx: int(owner)}) and 0xFFFF)
  if team >= 0: computer.call(bidPage, {eax: int(player), edx: int(team)})

method open(backstage: OriginalBackstage; action: PlayerAction; player: PlayerId) =
  let computer = backstage.computer
  case action
  of manage: computer.call(managePage, {eax: int(player)})
  of buy: computer.bid(player)
  of callUp:
    let nation = computer.memory.readPlayer(player).nation.get
    computer.call(callUpPage, {eax: int(player), edx: int(nation)})

method open(backstage: OriginalBackstage; page: TeamPage; team: ClubId) =
  let computer = backstage.computer
  case page
  of applicationTo: computer.applyForJob(team)
  of squadOf, generalInfoOf, transfersOf, tacticsOf, fixturesOf, printoutOf:
    computer.call(teamPages[page], {eax: int(team), edx: 0, ebx: 0})

method openCompetition(backstage: OriginalBackstage; competition: CompetitionId) =
  backstage.computer.call(competitionPage, {eax: int(competition)})

method openTable(backstage: OriginalBackstage; competition: CompetitionId; team: ClubId) =
  backstage.computer.call(tablePage, {eax: int(competition), edx: int(team)})

method openRules(backstage: OriginalBackstage; fixture: Fixture) =
  backstage.computer.call(rulesPage, {eax: int(fixture.competition), edx: fixture.round})

method openReport(backstage: OriginalBackstage; report: int) =
  ## The original reads the report into the place of the current match, which has to come back.
  let computer = backstage.computer
  let current = computer.memory.keepMatch
  computer.call(loadReport, {eax: computer.memory.readSlot, edx: report - 1})
  computer.memory.writeBytes(messagePlace, "\0")
  computer.call(reportPage, {eax: int(messagePlace)})
  computer.memory.bringBack(current)
