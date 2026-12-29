## Whole seasons with results that chance makes up, in all nine countries, against the original's.

import std/[options, os, sequtils]
import helpers/[known_runs, made_up_seasons, prepared_teams, states, suites, walks]
import host/[live_competitions, live_game]
import original_saves/[competition_reader, game_reader, original_memory]
import sim/teams
import sim/competitions/[competition_ranks, european_cups, league_plans]
import sim/countries/tournaments
import sim/teams/team_kinds
import sim/games except Player

# --- Remarkable pasts ---
# What seasons can begin with that is rare: winners who cannot take part again, or who have won
# twice, countries that nobody visits, and people who lead teams with a lot to play for.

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
  let banned = team_kinds.findTeam(game, bannedClubIn(1998)).get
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

# --- England, Scotland and Germany ---
# Seasons of England, Scotland and Germany with results that chance makes up, against the
# original's. They take the original a minute, so other leagues are in tests of their own.

const northernFolder = seasonsFolder({england, scotland, germany})

suite "the competitions of England, Scotland and Germany":
  comparedTest "go through a season with a European Championship":
    # By this seed, one team too many qualifies for the European Championship.
    let path = northernFolder / "1999-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 1999, seed = 1, prepare = proc (memory: OriginalMemory) =
        memory.letSmallClubWin(faCup, englishThird)
        memory.employ("Arsenal", "Celtic", "England"))
      season.playOn
      check season.pagesRead > 50
    else: skip()

  comparedTest "go through a season with a World Cup":
    let path = northernFolder / "1997-07"
    if fileExists(path):
      let season = newMadeUpSeason(path, 1997, seed = 2, prepare = proc (memory: OriginalMemory) =
        memory.offerMoney
        memory.leaveTraces
        memory.appointHosts
        memory.appointChampions(first = 3))
      season.playOn
      check season.pagesRead > 50
    else: skip()

# --- The Netherlands, Belgium and Portugal ---
# Seasons of the Netherlands, Belgium and Portugal with results that chance makes up, against the
# original's. They take the original a minute, so other leagues are in tests of their own.

const lowlandFolder = seasonsFolder({netherlands, belgium, portugal})

suite "the competitions of the Netherlands, Belgium and Portugal":
  comparedTest "go through a season after the European Championship":
    # By this seed, one of the clubs in the Dutch playoffs stays up, one goes up and one goes down.
    let path = lowlandFolder / "2000-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 2000, seed = 1, prepare = proc (memory: OriginalMemory) =
        memory.employ("Ajax", "Anderlecht", "Belgium"))
      season.playOn
      check season.pagesRead > 50
    else: skip()

  comparedTest "go through a season with a World Cup that the holders are the hosts of":
    let path = lowlandFolder / "2000-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 2005, seed = 50, hasTies = true,
                                   proc (memory: OriginalMemory) =
        memory.offerMoney
        memory.leaveTraces
        memory.letHostWin
        memory.letQualifiersBegin
        memory.appointHosts
        memory.appointChampions(first = 3))
      season.playOn
      check season.pagesRead > 50
    else: skip()

# --- France, Italy and Spain ---
# A season of France, Italy and Spain with results that chance makes up, against the original's.
# It takes the original half a minute, so other leagues are in tests of their own.

suite "the competitions of France, Italy and Spain":
  comparedTest "go through a season after the World Cup, with a holder who is banned":
    # By this seed, Spain has reserves in a place to go up, and in the division that their first
    # team goes down to.
    let path = {france, italy, spain}.seasonsFolder / "1998-07-16"
    if fileExists(path):
      let season = newMadeUpSeason(path, 1998, seed = 28, hasTies = true,
                                   proc (memory: OriginalMemory) =
        memory.offerMoney
        memory.leaveTraces
        memory.weaken
        memory.letBannedWin
        memory.letChampionsWin
        memory.employ("Juventus", "Barcelona", "Italy"))
      season.playOn
      check season.pagesRead > 50
    else: skip()
