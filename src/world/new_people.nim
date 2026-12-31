## Everybody that a new game begins with, out of the official files.

import std/[options, sequtils]
import ../io/[databases, game_files, official_databases, official_texts]
import ../sim/teams
import ../sim/start/[entries, first_day, manager_intake, player_intake, team_intake]
import ../ui/database_pages
import bookkeeping, landmarks, worlds

proc findFaults*(readOfficial: ReadOfficial; leagues: set[Country]): seq[DatabaseFault] =
  ## Why no game with these leagues can be made from the files.
  result = @[]
  template tryToRead(file: string; action: untyped) =
    try:
      let database {.inject.} = readOfficial(file).readAnyDatabase
      action
    except DatabaseError as error:
      result.add DatabaseFault(kind: unreadableFile, name: file, reason: error[].describe)
  tryToRead(teamFile): result.add database.readTeams.withoutStrangers.findFaults(leagues)
  tryToRead(playerFile): discard database.readPlayers
  tryToRead(managerFile): discard database.readManagers

proc findLeagues*(readOfficial: ReadOfficial): set[Country] =
  ## The leagues that a game from the files can have; none if they cannot be read.
  try:
    let players = readOfficial(playerFile).readAnyDatabase
    let clubs = toSeq(0 ..< players.len).mapIt(players.text(it, "Current Club"))
    readOfficial(teamFile).readAnyDatabase.readTeams.withoutStrangers.listLeagues(clubs)
  except DatabaseError: {}

proc addTeams*(world: World; readOfficial: ReadOfficial; mixesUpClubs: bool) =
  ## All clubs and countries. Whoever is from a country that the database does not have stays out,
  ## and so it is with players and managers.
  template game: untyped = world.game
  let entries = readOfficial(teamFile).readAnyDatabase.readTeams.withoutStrangers.withStandIns
  let divisions = world.names.index(competitions)
  entries.drawForNothing(world.random)
  game.clubs.items = newSeqOfCap[Club](entries.len)
  world.clubAnnals.items = newSeqOfCap[ClubAnnals](entries.len)
  for number, entry in entries:
    game.clubs.add entry.takeIn(ClubId(number), game, divisions, world.names)
  world.names.addOtherNames
  let (nationsByName, clubsByName) = (world.names.index(nations), world.names.index(clubs))
  for number, entry in entries:
    template team: untyped = game.clubs[ClubId(number)]
    if team.continent.isNone: team.nation = nationsByName.findTeam(entry.country)
    team.reserves = game.findReserves(team, clubsByName)
    team.newest.season = noYear
    world.clubAnnals.add ClubAnnals(season: emptyPage(), best: emptyPage())
  game.findTeams(world.names, mixesUpClubs)

proc addStandIns*(world: World) =
  ## Add the clubs that are none to a game that is without some of them, as those before 97/98
  ## were.
  template game: untyped = world.game
  let clubsByName = world.names.index(clubs)
  let missing = withStandIns(@[]).filterIt(clubsByName.findTeam(it.team.longName).isNone)
  if missing.len == 0: return
  let first = game.clubs.len
  for number, entry in missing:
    game.clubs.add entry.takeIn(ClubId(first + number), game, NameIndex(), world.names)
    world.clubAnnals.add ClubAnnals(season: emptyPage(), best: emptyPage())
  game.findTeams(world.names, mixesUpClubs = false)
  for number in first ..< game.clubs.len:
    game.clubs[ClubId(number)].newest.season = noYear
    game.completeTeam(ClubId(number), world.random)
    game.beginTeam(ClubId(number), world.random)
  game.sortByName

proc noteDearestTransfer*(world: World) =
  ## The dearest one of the world before the game. A database without the player has none, nor has
  ## one of another season.
  if world.game.firstSeason != usualSeason.first: return
  let clubsByName = world.names.index(clubs)
  let nation = int(world.game.specialNations[theEnglish].get)
  let firstName = world.names.numberOf("Alan", firstNames, nation)
  let secondName = world.names.numberOf("Shearer", familyNames, nation)
  if firstName.isNone or secondName.isNone: return
  world.game.dearestTransfer = FeeRecord(
    date: some(Date(year: usualSeason.first, month: 7, day: 26)), fee: 15_000_000,
    firstName: firstName.get, secondName: secondName.get,
    otherClub: clubsByName.findTeam("Blackburn"), newClub: clubsByName.findTeam("Newcastle"))

proc addPlayers*(world: World; readOfficial: ReadOfficial) =
  ## Those who matter for this game. The names of all others are kept too, for players who are made
  ## up later.
  template game: untyped = world.game
  let (nationsByName, clubsByName) = (world.names.index(nations), world.names.index(clubs))
  let season = readOfficial.readSeason
  var entries = readOfficial(playerFile).readAnyDatabase.readPlayers(season)
  entries.keepItIf(nationsByName.findTeam(it.country).isSome)
  let newcomers = entries.choosePlayers(game, nationsByName, clubsByName,
                                        clubsByName.findUnknownClub, world.random)
  for entry in entries.mitems:
    world.names.shareNames(entry.player, nationsByName.findNation(entry.country))
  for _ in 1 .. 2: discard world.random.below(6) # the original draws these for nothing
  game.players.items = newSeqOfCap[Player](newcomers.len + guestRoom)
  world.playerAnnals.items = newSeqOfCap[PlayerAnnals](newcomers.len)
  for newcomer in newcomers:
    let id = PlayerId(game.players.len)
    game.players.add entries[newcomer.place].takeIn(newcomer, world.random)
    if game.isReal(newcomer.club): game.clubs[newcomer.club].joinSquad(id)
    world.playerAnnals.add PlayerAnnals()
  world.noteDearestTransfer

proc addManagers*(world: World; readOfficial: ReadOfficial; mixesUpDates: bool) =
  template game: untyped = world.game
  let (nationsByName, clubsByName) = (world.names.index(nations), world.names.index(clubs))
  let season = readOfficial.readSeason
  var entries = readOfficial(managerFile).readAnyDatabase.readManagers(season).filterIt(
    nationsByName.findTeam(it.country).isSome)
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
  for entry in readOfficial(extraNamesFile).readExtraNames:
    let nation = nationsByName.find(entry.country)
    if nation.isNone: continue
    if entry.firstName != "": discard world.names.share(entry.firstName, firstNames, nation.get)
    if entry.familyName != "": discard world.names.share(entry.familyName, familyNames, nation.get)

proc addCareers*(world: World; readOfficial: ReadOfficial;
                 losesSingleNames, keepsWrongYears: bool) =
  ## What the players did before the game, as far as it is known.
  let (clubsByName, season) = (world.names.index(clubs), readOfficial.readSeason)
  var reader = world.game.newReader(world.names.index(nations), clubsByName,
                                    clubsByName.findUnknownClub, season, losesSingleNames,
                                    keepsWrongYears)
  for entry in readOfficial(careerFile).readCareers(season = season) &
      readOfficial(olderCareerFile).readCareers(hasCaps = false, season):
    let found = reader.take(world.game, entry)
    if found.isSome: world.playerAnnals[found.get.id].career = found.get.career
