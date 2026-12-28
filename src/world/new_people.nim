## Everybody that a new game begins with, out of the official files.

import std/options
import ../io/[databases, official_databases, official_files, official_texts]
import ../sim/[career_intake, entries, manager_intake, player_intake, team_intake, teams]
import landmarks, worlds

proc addTeams*(world: World; readOfficial: ReadOfficial; mixesUpClubs: bool) =
  ## All clubs and countries.
  template game: untyped = world.game
  let entries = readOfficial("tmdata.db1").readDatabase.readTeams
  let divisions = world.names.index(competitions)
  let chosen = entries.chooseTeams(game.playedLeagues, world.random)
  for place in chosen:
    let id = ClubId(game.clubs.len)
    game.clubs.add entries[place].takeIn(id, game, divisions, world.names)
  let (nationsByName, clubsByName) = (world.names.index(nations), world.names.index(clubs))
  for number, place in chosen:
    template team: untyped = game.clubs[ClubId(number)]
    if team.continent.isNone: team.nation = nationsByName.findTeam(entries[place].country)
    team.reserves = game.findReserves(team, clubsByName)
    team.newest.season = noYear
    world.clubAnnals.add ClubAnnals(season: emptyPage(), best: emptyPage())
  game.findTeams(world.names, mixesUpClubs)

proc noteDearestTransfer*(world: World) =
  ## The dearest one of the world before the game. A database without the player has none.
  let clubsByName = world.names.index(clubs)
  let nation = int(world.game.specialNations[theEnglish].get)
  let firstName = world.names.numberOf("Alan", firstNames, nation)
  let secondName = world.names.numberOf("Shearer", familyNames, nation)
  if firstName.isNone or secondName.isNone: return
  world.game.dearestTransfer = FeeRecord(
    date: some(Date(year: 1997, month: 7, day: 26)), fee: 15_000_000 * world.game.priceLevel,
    firstName: firstName.get, secondName: secondName.get,
    otherClub: clubsByName.findTeam("Blackburn"), newClub: clubsByName.findTeam("Newcastle"))

proc addPlayers*(world: World; readOfficial: ReadOfficial) =
  ## Those who matter for this game. The names of all others are kept too, for players who are made
  ## up later.
  template game: untyped = world.game
  var entries = readOfficial("players.db1").readDatabase.readPlayers
  let (nationsByName, clubsByName) = (world.names.index(nations), world.names.index(clubs))
  let newcomers = entries.choosePlayers(game, nationsByName, clubsByName,
                                        clubsByName.findUnknownClub, world.random)
  for entry in entries.mitems:
    world.names.shareNames(entry.player, nationsByName.findNation(entry.country))
  for _ in 1 .. 2: discard world.random.below(6) # the original draws these for nothing
  for newcomer in newcomers:
    let id = PlayerId(game.players.len)
    game.players.add entries[newcomer.place].takeIn(newcomer, world.random)
    if game.isReal(newcomer.club): game.clubs[newcomer.club].joinSquad(id)
    world.playerAnnals.add PlayerAnnals()
  world.noteDearestTransfer

proc addManagers*(world: World; readOfficial: ReadOfficial; mixesUpDates: bool) =
  template game: untyped = world.game
  var entries = readOfficial("mgdata.db1").readDatabase.readManagers
  let (nationsByName, clubsByName) = (world.names.index(nations), world.names.index(clubs))
  for boss in entries.chooseManagers(game, nationsByName, clubsByName,
                                     clubsByName.findUnknownClub, world.random):
    template entry: untyped = entries[boss.place]
    world.names.shareNames(entry.manager, boss.nation)
    let id = ManagerId(game.managers.len)
    game.managers.add entry.takeIn(boss, game)
    game.employ(id, entry, mixesUpDates)
    world.managerNotes.add @[]

proc addExtraNames*(world: World; readOfficial: ReadOfficial) =
  ## More names for players who are made up. Those from countries that are not in the game stay out.
  discard world.random.below(3) # the original draws one for nothing
  let nationsByName = world.names.index(nations)
  for entry in readOfficial("exnmes.txt").readExtraNames:
    let nation = nationsByName.find(entry.country)
    if nation.isNone: continue
    if entry.firstName != "": discard world.names.share(entry.firstName, firstNames, nation.get)
    if entry.familyName != "": discard world.names.share(entry.familyName, familyNames, nation.get)

proc addCareers*(world: World; readOfficial: ReadOfficial;
                 losesSingleNames, keepsWrongYears: bool) =
  ## What the players did before the game, as far as it is known.
  let clubsByName = world.names.index(clubs)
  var reader = world.game.newReader(world.names.index(nations), clubsByName,
                                    clubsByName.findUnknownClub, losesSingleNames,
                                    keepsWrongYears)
  for entry in readOfficial("plhist98.bin").readCareers:
    let found = reader.take(world.game, entry)
    if found.isSome: world.playerAnnals[found.get.id].career = found.get.career
