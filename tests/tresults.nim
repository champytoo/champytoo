## What follows from the result of a match: in tables and cups, for both teams, and what is said.

import std/[options, os, random, sequtils, sets, strutils]
import host/[computer, fraction_calls, live_draws, live_game, live_match, live_tables,
             manager_careers, processor]
import original_saves/[addresses, original_memory, random_reader]
import sim/games except Player
import sim/[competition_ranks, matches, prizes, results, squads, team_names, teams]
import countries, leagues, pairs, player, states, suites, walks

const
  settleAt = 0x2401C'u32
  silentAt = 0xA4495F'u32.listed
  seed = 1997
  firstVote = 1998
  photoAt = 0x97F400'u32.listed ## the name of the one that is shown with the next page
  (perPointAt, forWinnerAt) = (0x28'u32, 0x38'u32) ## money, in a competition

func tournaments(game: Game): array[2, CompetitionId] =
  [game.famous[worldCup], game.famous[europeanChampionship]]

func listPairs(memory: OriginalMemory; game: Game; id: CompetitionId; round: int;
               random: var Rand): array[MatchSide, ClubId] =
  ## Two teams that could meet there: from a table, from a tie, or from all that take part.
  var teams: seq[ClubId]
  if game.isInTable(id, round):
    let groups = memory.countGroups(id)
    if groups > 0: teams = memory.readTable(id, random.rand(groups - 1)).lines.mapIt(it.club)
  else:
    let ties = memory.readTies(id).filterIt(it.home.team.isSome and it.away.team.isSome)
    if ties.len > 0 and random.rand(2) > 0:
      let tie = random.sample(ties)
      return [tie.home.team.get, tie.away.team.get]
    for contender in memory.readContenders(id):
      if contender.team.isSome: teams.add contender.team.get
    if teams.len < 2 or random.rand(3) == 0: teams = memory.readEntrants(id)
    if teams.len < 2: teams = toSeq(ids(game.clubs)).filterIt(
      game.isNational(it) == (game.competitions[id].kind == international))
  teams = teams.deduplicate
  if teams.len < 2: return
  let first = random.sample(teams)
  [first, random.sample(teams.filterIt(it != first))]

proc makeUpResult(memory: OriginalMemory; game: Game; id: CompetitionId; round: int;
                  random: var Rand): Option[Match] =
  ## A match of this round that is over somehow, if it can be played.
  if not game.isInTable(id, round) and game.round(id, round).stage == noStage: return
  let teams = memory.listPairs(game, id, round, random)
  if teams[homeSide] == teams[awaySide]: return
  var match = memory.readMatch
  match.competition = some(id)
  match.round = round
  match.venue = random.sample([teams[homeSide], teams[homeSide], teams[awaySide],
                               ClubId(random.rand(1 .. game.clubs.len - 1))])
  match.decision = undecided
  for side, team in match.teams.mpairs:
    team.club = some(teams[side])
    team.importance = random.rand(1 .. 20)
    team.standing = random.rand(20 .. 200)
    team.goals = random.sample([0, 0, 1, 1, 2, 3, 5])
    team.firstLegGoals = random.sample([0, 0, 0, 1, 2])
    team.shotsOnTarget = random.rand(12)
    team.shotsOffTarget = random.rand(12)
    team.corners = random.rand(12)
  let sums = [match.teams[homeSide].goalsInTie, match.teams[awaySide].goalsInTie]
  if sums[0] == sums[1]: match.decision = random.rand(Decision)
  if game.findConsequence(match) == winsCup and id in game.tournaments and
      game.today.get.year < firstVote: return # They have no next host yet.
  some(match)

func describe(match: Match): string =
  ## What an error says of a match.
  let (home, away) = (match.teams[homeSide], match.teams[awaySide])
  "$1 $2+$3 : $4+$5 $6, $7 in round $8 of $9".format(home.club.get, home.goals, home.firstLegGoals,
    away.goals, away.firstLegGoals, away.club.get, match.decision, match.round,
    match.competition.get)

proc offerMoney(memory: OriginalMemory) =
  ## Let there be something to win in all competitions.
  for id in ids(memory.readGame.competitions):
    memory.write(id.placeOf.address + perPointAt, float(1000 + int(id)))
    memory.write(id.placeOf.address + forWinnerAt, float(50_000 + int(id)))

proc settle(computer: Computer; match: Match): Note =
  ## Without pages.
  let memory = computer.memory
  memory.writeMatch(match)
  computer.call(settleAt, noRegisters)
  Note(what: match.describe, result: $memory.readRandom & " " & memory.readText(photoAt))

proc promiseBonuses(memory: OriginalMemory; team: Club) =
  ## Let the wages of the team go up with a European trophy, which shows best if they are low.
  const lowWage = 400.0
  for id in team.squadPlayers:
    var player = memory.readPlayer(id)
    player.bonuses.incl europeanTrophyBonus
    player.wage = lowWage
    memory.writePlayer(id, player)

proc settleFinals(computer: Computer): seq[Note] =
  ## Finals of the tournaments, each won by another country, and by a club with a photo of its own.
  let memory = computer.memory
  let game = memory.readGame
  proc playFinal(id: CompetitionId; last: int; winner, loser: ClubId): Note =
    var match = memory.readMatch
    (match.competition, match.round, match.venue) = (some(id), last, winner)
    match.decision = undecided
    for side, team in match.teams.mpairs:
      team.club = some([winner, loser][ord(side)])
      team.goals = 2 - ord(side)
      team.firstLegGoals = 0
    computer.settle(match)
  func listFinals(id: CompetitionId): seq[int] =
    toSeq(0 .. game.competitions[id].rounds.high).filterIt(game.isFinal(id, it))
  result = @[]
  for id in game.tournaments:
    for last in id.listFinals:
      for country in Country:
        for nation in game.leagues[country].nations:
          for loser in [game.leagues[england].nations[0], game.leagues[spain].nations[0]]:
            if nation != loser: result.add playFinal(id, last, nation, loser)
  for last in game.famous[championsLeague].listFinals:
    for name in ["Juventus", "Dortmund", "Borussia MGB", "Arsenal"]:
      memory.promiseBonuses(game.clubs[game.findTeam(name).get])
      result.add playFinal(game.famous[championsLeague], last, game.findTeam(name).get, brentford)

proc settleMany(computer: Computer; rounds: int): seq[Note] =
  ## So many times a match of each round of each competition.
  let memory = computer.memory
  var random = initRand(seed)
  memory.offerMoney
  result = @[]
  for turn in 1 .. rounds:
    let game = memory.readGame
    for id in ids(game.competitions):
      for round in 0 ..< game.competitions[id].rounds.len:
        var match = memory.makeUpResult(game, id, round, random)
        if match.isNone: continue
        if game.findConsequence(match.get) == needsReplay:
          inc match.get.teams[homeSide].goals # There are pages about replays, whatever we say.
        result.add computer.settle(match.get)

proc lead(memory: OriginalMemory; team: ClubId) =
  ## Let one more person lead a team, if there is room.
  const mostHumans = 16
  let game = memory.readGame
  if game.clubs[team].manager.isSome and not game.isLedByHuman(team) and
      game.humans.len < mostHumans: memory.appoint(team, game.humans.len)

proc listCareers(player: Player): seq[string] =
  ## What is written about all persons who play.
  let game = player.computer.memory.readGame
  result = @[]
  for human in game.humans.items: result.add $player.computer.readCareer(human.manager)

proc watchResult(pair: Pair; match: Match) =
  ## Let the match be over, and go through all that is said about it.
  let where = match.describe
  for player in [pair.original, pair.port]: player.computer.memory.writeMatch(match)
  var isOver = pair.begin(settleAt, noRegisters, where).isSome
  while not isOver: isOver = pair.press(doneControl, where).isSome

proc watchMany(pair: Pair): set[Consequence] =
  ## A match with each consequence for clubs and for countries, which people lead.
  var random = initRand(seed)
  var seen: HashSet[(Consequence, bool)]
  let memory = pair.original.computer.memory
  let competitions = memory.readGame.competitions
  result = {}
  for id, competition in competitions:
    for round in 0 ..< competition.rounds.len:
      let game = memory.readGame
      let match = memory.makeUpResult(game, id, round, random)
      if match.isNone: continue
      let consequence = game.findConsequence(match.get)
      let sort = (consequence, competition.kind == international)
      if seen.containsOrIncl(sort): continue
      result.incl consequence
      for player in [pair.original, pair.port]:
        for team in match.get.teams: player.computer.memory.lead(team.club.get)
      pair.watchResult(match.get)

proc watchDefeats(pair: Pair; id: ClubId; competition: CompetitionId) =
  ## A team that is known more or less well loses to a weak one.
  let memory = pair.original.computer.memory
  let game = memory.readGame
  for standing in [119, 120, 150, 151]:
    for player in [pair.original, pair.port]:
      var club = game.clubs[id]
      (club.reputation, club.extraReputation, club.squadQuality) = (20, 0, 2 * (standing - 100))
      player.computer.memory.writeClub(id, club)
    var match = memory.readMatch
    (match.competition, match.round, match.venue) = (some(competition), 0, id)
    match.decision = undecided
    for side, team in match.teams.mpairs:
      team.club = some([id, brentford][ord(side)])
      (team.goals, team.firstLegGoals) = (4 * ord(side), 0)
      (team.standing, team.importance) = (180 - 160 * ord(side), 20)
    pair.watchResult(match)

proc watchReplay(pair: Pair; random: var Rand) =
  ## A draw in the first round where that means a replay, a week later or more.
  let memory = pair.original.computer.memory
  let game = memory.readGame
  for id, competition in game.competitions:
    for number, round in competition.rounds:
      if round.isSemiFinal or game.isFinal(id, number): continue
      var match = memory.makeUpResult(game, id, number, random)
      if match.isNone: continue
      match.get.teams[awaySide].goals = match.get.teams[homeSide].goals
      if game.findConsequence(match.get) != needsReplay: continue
      pair.watchResult(match.get)
      return
  raise newException(Mismatch, "there is no replay anywhere")

let snapshots = [seasonFolder / "1998-03",
                 seasonsFolder({england, scotland, germany}) / "1997-08",
                 seasonsFolder({france, italy, spain}) / "1998-05"]

suite "results":
  test "change tables, cups and teams as in the original":
    for path in snapshots:
      if not fileExists(path):
        skip()
        continue
      let pair = newPair(path)
      for player in [pair.original, pair.port]: player.computer.memory.write(silentAt, 1'u8)
      pair.doBoth(proc (computer: Computer): seq[Note] = computer.settleMany(rounds = 1))
      pair.compareLeagues

  test "show the winners of a final as in the original":
    if fileExists(snapshots[0]):
      let pair = newPair(snapshots[0])
      for player in [pair.original, pair.port]: player.computer.memory.write(silentAt, 1'u8)
      pair.doBoth(settleFinals)
      pair.compareLeagues
    else: skip()

  test "are told to those who lead the teams as in the original":
    if fileExists(snapshots[0]):
      var pair = newPair(snapshots[0])
      pair.ignoresAnswers = true
      check pair.watchMany == {low(Consequence) .. high(Consequence)}
      check pair.original.listCareers == pair.port.listCareers
      pair.compareLeagues
    else: skip()

  test "shock everybody if a good team loses, as in the original":
    if fileExists(snapshots[0]):
      var pair = newPair(snapshots[0])
      pair.ignoresAnswers = true
      let game = pair.original.computer.memory.readGame
      for id in [arsenal, barcelona]: # whose league is played, and is not
        pair.watchDefeats(id, game.famous[uefaCup])
      pair.compareLeagues
    else: skip()

  test "lead to replays from each day of a week as in the original":
    if fileExists(snapshots[0]):
      var pair = newPair(snapshots[0])
      pair.ignoresAnswers = true
      var random = initRand(seed)
      for day in countdown(7, 1): # so that the Wednesday before is still free
        pair.goTo(Date(year: 1998, month: 3, day: day))
        pair.watchReplay(random)
      pair.compareLeagues
    else: skip()

suite "prizes":
  test "are paid and announced as in the original":
    const payAt = 0x33E6C'u32
    var pair = newPair(mainMenu)
    pair.ignoresAnswers = true
    var pages = 0
    for id, competition in pair.port.computer.memory.readGame.competitions:
      let round = int(id) mod max(1, competition.rounds.len)
      for reason in PrizeReason:
        let team = if (int(id) + ord(reason)) mod 3 == 0: chelsea else: arsenal
        let amount = float(int(id) * 12_345 + ord(reason) * 1_000)
        let arguments = @(amount.halves) & @[ord(reason), int(id), round, int(id) mod 5,
                                             1 + int(id) mod 25]
        let where = $reason & " in " & $id
        if pair.begin(payAt, {eax: int(team)}, arguments, where).isNone:
          inc pages
          pair.press(doneControl, where)
    check pages > int(pair.port.computer.memory.readGame.competitions.len)
    pair.compareEverything(pointerScratch)
