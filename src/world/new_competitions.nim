## The competitions of a new game.

import std/[sequtils, tables]
import ../sim/competitions/[official_competitions, past_finals]
import landmarks, worlds

proc addCompetitions*(world: World) =
  ## All of them, but without who has won them before: there are no teams yet.
  let officials = officialCompetitions(world.game.playedLeagues)
  for _ in 1 .. 2: # the original names them once more when it has the teams
    for number, official in officials:
      for text in official.texts: discard world.names.share(text, competitions, number)
  var numbers: Table[string, CompetitionId]
  for number, official in officials:
    numbers[official.mark] = CompetitionId(number)
    world.game.competitions.add official.competition
    let table = LeagueTable(pointsPerWin: official.competition.pointsPerWin)
    world.campaigns.add Campaign(
      tables: newSeqWith(official.competition.groups, table), photo: official.photo,
      pointMoney: official.pointMoney, winnerMoney: official.winnerMoney)
  world.game.findCompetitions(numbers)

proc addPastFinals*(world: World; mixesUpClubs: bool) =
  ## Who has won each competition in the years before, now that there are teams.
  let (clubsByName, nationsByName) = (world.names.index(clubs), world.names.index(nations))
  let unknown = clubsByName.findUnknownClub
  let finals = readPastFinals()
  for number, official in officialCompetitions(world.game.playedLeagues):
    let isOfNations = official.competition.kind == international
    func find(name: string): Option[ClubId] =
      let wanted = if mixesUpClubs: name.misname else: name
      let club = if isOfNations: none(ClubId) else: clubsByName.findTeam(wanted)
      some(if club.isSome: club.get else: nationsByName.findTeam(wanted).get(unknown))
    for final in finals.getOrDefault(official.mark):
      world.campaigns[CompetitionId(number)].finals.add PastFinal(
        year: final.year, host: (if final.host == "": none(ClubId) else: find(final.host)),
        winner: (if final.winner.isSome: find(final.winner.get) else: none(ClubId)),
        runnerUp: find(final.runnerUp), isShared: final.isShared)
