## What seasons can begin with that is rare: winners who cannot take part again, or who have won
## twice, countries that nobody visits, and people who lead teams with a lot to play for.

import std/[options, sequtils]
import host/[live_draws, live_game, live_players, live_tables]
import original_saves/[competition_reader, game_reader, original_memory]
import other_seasons, walks
import sim/teams
import sim/competitions/[competition_ranks, european_cups, league_plans]
import sim/countries/tournaments
import sim/teams/team_kinds
import sim/games except Player

const
  losersAt = [0x5CB'u32, 0x5CD] ## in a competition: who has lost a semi-final
  internationalsAt = 0x11C'u32 ## in a player
  (perPointAt, forWinnerAt) = (0x28'u32, 0x38'u32) ## money, in a competition

proc offerMoney*(memory: OriginalMemory) =
  ## Let there be something to win in all competitions.
  const (perPoint, forWinner) = (1000, 50_000)
  for id in memory.readGame.competitions.ids:
    memory.write(id.placeOf.address + perPointAt, float(perPoint + int(id)))
    memory.write(id.placeOf.address + forWinnerAt, float(forWinner + int(id)))

proc leaveTraces*(memory: OriginalMemory) =
  ## Let all players have done something for their countries, and somebody have lost a semi-final.
  for number in 0 ..< memory.countPlayers:
    memory.write(PlayerId(number).placeOf.address + internationalsAt, 0x0101010101010101'u64)
  let cup = memory.readGame.famous[worldCup]
  for i, place in losersAt: memory.write(cup.placeOf.address + place, int16(i + 1))

proc weaken*(memory: OriginalMemory) =
  ## Let the countries that choose first be ones that others do not travel to.
  let game = memory.readGame
  for id in game.clubs.ids:
    if not game.isNational(id) or not (game.isBritish(id) or game.isPlayed(id)): continue
    var club = game.clubs[id]
    (club.squadQuality, club.reputation, club.extraReputation, club.developed) = (150, 10, 0, 1)
    memory.writeClub(id, club)

proc letBannedWin*(memory: OriginalMemory) =
  ## Let the club that is banned in 1998 have won two of the cups.
  let game = memory.readGame
  let banned = game.findTeam(bannedClubIn(1998)).get
  for cup in [cupWinnersCup, uefaCup]: memory.setLastFinal(game.famous[cup], some(banned))

proc letChampionsWin*(memory: OriginalMemory) =
  ## Let the champions have won the cups of their countries too, against those who were second.
  let game = memory.readGame
  for country, cup in nationalCups:
    if not game.leagues[country].isPlayed: continue
    let (winner, second) = memory.readLastFinal(game.famous[topDivisions[country]])
    memory.setLastFinal(game.famous[cup], some(winner), some(second))

proc letHostWin*(memory: OriginalMemory) =
  ## Let the country that holds the next World Cup have won the last one.
  let game = memory.readGame
  let cup = game.famous[worldCup]
  memory.setLastFinal(cup, game.competitions[cup].host)

proc letQualifiersBegin*(memory: OriginalMemory) =
  ## Let the qualifiers of the World Cup have their first season behind them, in which nobody has
  ## won. The teams are in the order in which they were drawn, and their tables in another one.
  let cup = memory.readGame.famous[worldCupQualifiers]
  let teams = memory.readDraw(cup).mapIt(it.home.team.get)
  var first = 0
  for group in 0 ..< memory.readGame.competitions[cup].groups:
    var table = memory.readTable(cup, group)
    let size = table.lines.len
    var played = newSeq[int](size)
    for i, match in listMatches(size, meetings = 2):
      if i div (size div 2) >= worldCupQualifierPlan.firstOfLater: break
      for line in match: inc played[line]
    for line in table.lines.mitems:
      let count = played[teams.find(line.club) - first]
      (line.played, line.points) = (count, count)
      line.home.drawn = count
    memory.writeTable(cup, group, table)
    first += size

proc letSmallClubWin*(memory: OriginalMemory; cup, division: FamousCompetition) =
  ## Let a club of a low division have won a cup, which leads to Europe.
  let game = memory.readGame
  let club = memory.readTable(game.famous[division], 0).lines[0].club
  memory.setLastFinal(game.famous[cup], some(club))

proc findManager(memory: OriginalMemory; game: Game; team: ClubId) =
  ## Let somebody who is free lead a country.
  for id, manager in game.managers:
    if manager.club.isSome or manager.human.isSome or memory.readManager(id).club.isSome: continue
    var (club, chosen) = (game.clubs[team], manager)
    club.manager = some(id)
    chosen.club = some(team)
    memory.writeClub(team, club)
    memory.writeManager(id, chosen)
    return

proc appointHosts*(memory: OriginalMemory) =
  ## Let people lead some national teams: England, and those that hold a tournament.
  let game = memory.readGame
  var teams = @[game.leagues[england].nations[0]]
  for name in [worldCup, europeanChampionship]:
    let host = game.competitions[game.famous[name]].host.get
    if host notin teams: teams.add host
  for number, team in teams:
    if game.clubs[team].manager.isNone: memory.findManager(game, team)
    memory.appoint(team, number)

proc appointChampions*(memory: OriginalMemory; first: int) =
  ## Let people lead the last champions of the countries, who are in the Champions League. The
  ## first people may lead others.
  let game = memory.readGame
  var number = first
  for country, division in topDivisions:
    if game.leagues[country].isPlayed:
      memory.appoint(memory.readLastFinal(game.famous[division])[0], number)
      inc number
