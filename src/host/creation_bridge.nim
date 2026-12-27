## Everybody and everything that a new game begins with, read from the official files by the port
## and put into the original's memory.

import std/options
import ../io/[databases, layouts, official_databases, official_texts, records]
import ../sim/[entries, games, manager_intake, name_book, past_finals, player_intake, random,
    team_intake, teams]
import computer, disk, guest_memory, layout, live_game, live_name_book, live_random

type KnownTeam = tuple[place: Address, name: string, holder: NameHolder]

const
  (clubCount, playerCount, managerCount) = (0xA3AF6A'u32, 0xA3AF32'u32, 0xA3AF30'u32)
  unknownOfTeams = 0x27'u32 ## where in their records; -1 at first
  dearestTransferAt = 0xA433A8'u32
  dearestTransferSize = 0x19
  commentaryAt = 0x1516F8'u32
  commentaryCount = 0xA3AF28'u32
  unknownClub = "Minor Team"
  knownTeams: seq[KnownTeam] = @[(0xA3AF40'u32, unknownClub, clubs),
    (0xA3AF38'u32, "Retired", clubs), (0xA3AF42'u32, "Non League", clubs),
    (0xA3AF48'u32, "Free Transfer", clubs), (0xA3AF5C'u32, "Schoolboy", clubs),
    (0xA3AF70'u32, "England", nations), (0xA3AF74'u32, "Scotland", nations),
    (0xA3AF66'u32, "Northern Ireland", nations), (0xA3AF6E'u32, "Republic Of Ireland", nations),
    (0xA3AF64'u32, "Wales", nations), (0xA3AF4E'u32, "Italy", nations),
    (0xA3AF6C'u32, "Germany", nations), (0xA3AF68'u32, "France", nations),
    (0xA3AF72'u32, "Spain", nations), (0xA3AF62'u32, "Holland", nations),
    (0xA3AF60'u32, "Belgium", nations), (0xA3AF58'u32, "Portugal", nations),
    (0xA3AF54'u32, "Angola", nations), (0xA3AF5A'u32, "Brazil", nations),
    (0xA3AF52'u32, "Mozambique", nations), (0xA3AF44'u32, "Jamaica", nations),
    (0xA3AF4A'u32, "Benfica", clubs), (0xA3AF3C'u32, "FC Porto", clubs),
    (0xA3AF5E'u32, "Sporting Lisbon", clubs), (0xA3AF56'u32, "Liverpool", clubs),
    (0xA3AF4C'u32, "Man Utd", clubs), (0xA3AF3E'u32, "Real Madrid", clubs),
    (0xA3AF46'u32, "Barcelona", clubs)] ## where the original keeps their numbers

proc readOfficial*(computer: Computer; name: string): string =
  ## The contents of a file that the game comes with.
  let path = computer.disk.findPath(name)
  if path.isNone: raise newException(IOError, "there is no " & name)
  readFile(path.get)

proc writeKnownTeams(memory: GuestMemory; book: NameBook; mixesUpClubs: bool) =
  let (clubsByName, nationsByName) = (book.index(clubs), book.index(nations))
  let unknown = clubsByName.find(unknownClub).get
  for (place, rightName, holder) in knownTeams:
    let name = if mixesUpClubs: rightName.misname else: rightName
    let number = if holder == clubs: clubsByName.find(name).get(unknown)
                 else: nationsByName.find(name).get(-1)
    memory.write(place.listed, int16(number))

proc writeTeams(memory: GuestMemory; live: LiveBook; teams: List[ClubId, Club]) =
  memory.write(clubCount.listed, int16(teams.len))
  for id, team in teams:
    memory.writeClub(id, team)
    memory.writeNames(live, id, team)
    memory.write(id.placeOf.address + unknownOfTeams, -1'i16)

proc loadTeams*(computer: Computer; mixesUpClubs: bool) =
  ## All clubs and countries.
  let memory = computer.memory
  let entries = computer.readOfficial("tmdata.db1").readDatabase.readTeams
  var game = memory.readGame
  var random = memory.readRandom
  var live = memory.readBook
  let divisions = live.book.index(competitions)
  let chosen = entries.chooseTeams(memory.readPlayedLeagues, random)
  for place in chosen:
    let id = ClubId(game.clubs.len)
    game.clubs.add entries[place].takeIn(id, game, divisions, live.book)
  let (nationsByName, clubsByName) = (live.book.index(nations), live.book.index(clubs))
  for i, place in chosen:
    template team: untyped = game.clubs[ClubId(i)]
    if team.continent.isNone: team.nation = nationsByName.findTeam(entries[place].country)
    team.reserves = game.findReserves(team, clubsByName)
  computer.writeBook(live)
  memory.writeTeams(live, game.clubs)
  memory.writeKnownTeams(live.book, mixesUpClubs)
  memory.writeRandom(random)

func findUnknownClub*(index: NameIndex): ClubId = index.findTeam(unknownClub).get
  ## The club of all those whose club is not in the game.

proc writeDearestTransfer(memory: GuestMemory; live: LiveBook; game: Game) =
  ## The dearest one of the world so far.
  let clubsByName = live.book.index(clubs)
  let nation = int(game.leagues[england].nations[0])
  var transfer = FeeRecord(
    date: some(Date(year: 1997, month: 7, day: 26)), fee: 15_000_000 * game.priceLevel,
    firstName: live.book.numberOf("Alan", firstNames, nation).get,
    secondName: live.book.numberOf("Shearer", familyNames, nation).get,
    otherClub: clubsByName.findTeam("Blackburn"),
    newClub: clubsByName.findTeam("Newcastle"))
  let place = memory.place(dearestTransferAt.listed, dearestTransferSize)
  openRecord(place, dearestTransferSize, isWriting = true).exchange(transfer)

proc findKnownTeams*(computer: Computer; mixesUpClubs: bool) =
  ## Note after a saved game is restored which teams are the ones that the rules know.
  computer.memory.writeKnownTeams(computer.memory.readBook.book, mixesUpClubs)

proc forgetDearestTransfer*(computer: Computer) =
  ## Go back to the one from before the game.
  computer.memory.writeDearestTransfer(computer.memory.readBook, computer.memory.readGame)

proc loadPlayers*(computer: Computer) =
  ## Those who matter for this game. The names of all others are kept too, for players who are made
  ## up later.
  let memory = computer.memory
  var entries = computer.readOfficial("players.db1").readDatabase.readPlayers
  var game = memory.readGame
  var random = memory.readRandom
  var live = memory.readBook
  let (nationsByName, clubsByName) = (live.book.index(nations), live.book.index(clubs))
  let newcomers = entries.choosePlayers(game, nationsByName, clubsByName,
                                        clubsByName.findUnknownClub, random)
  for entry in entries.mitems:
    live.book.shareNames(entry.player, nationsByName.findNation(entry.country))
  for _ in 1 .. 2: discard random.below(6) # the original draws these for nothing
  computer.writeBook(live)
  for newcomer in newcomers:
    let id = PlayerId(game.players.len)
    game.players.add entries[newcomer.place].takeIn(newcomer, random)
    if game.isReal(newcomer.club): game.clubs[newcomer.club].joinSquad(id)
    memory.writePlayer(id, game.players[id])
    memory.writeNames(live, id, game.players[id])
  for id, club in game.clubs: memory.writeClub(id, club)
  memory.write(playerCount.listed, int16(game.players.len))
  memory.writeDearestTransfer(live, game)
  memory.writeRandom(random)

proc employ(game: var Game; id: ManagerId; entry: ManagerEntry; mixesUpDates: bool) =
  ## Let everybody know of a manager who came into the game.
  template manager: untyped = game.managers[id]
  let team = if manager.club.isSome: manager.club else: manager.nationalTeam
  if team.isSome: game.clubs[team.get].hire(id, entry, mixesUpDates)
  if entry.isPlaying:
    manager.player = manager.findSelf(game.players)
    if manager.player.isSome: game.players[manager.player.get].manager = some(id)

proc loadManagers*(computer: Computer; mixesUpDates: bool) =
  let memory = computer.memory
  var entries = computer.readOfficial("mgdata.db1").readDatabase.readManagers
  var game = memory.readGame
  var random = memory.readRandom
  var live = memory.readBook
  let (nationsByName, clubsByName) = (live.book.index(nations), live.book.index(clubs))
  for boss in entries.chooseManagers(game, nationsByName, clubsByName,
                                     clubsByName.findUnknownClub, random):
    template entry: untyped = entries[boss.place]
    live.book.shareNames(entry.manager, boss.nation)
    let id = ManagerId(game.managers.len)
    game.managers.add entry.takeIn(boss, game)
    game.employ(id, entry, mixesUpDates)
  computer.writeBook(live)
  for id, manager in game.managers:
    memory.writeManager(id, manager)
    memory.writeNames(live, id, manager)
    if manager.player.isSome: memory.writePlayer(manager.player.get,
                                                 game.players[manager.player.get])
  for id, club in game.clubs: memory.writeClub(id, club)
  memory.write(managerCount.listed, int16(game.managers.len))
  memory.writeRandom(random)

proc loadExtraNames*(computer: Computer) =
  ## More names for players who are made up. Those from countries that are not in the game stay out.
  let memory = computer.memory
  var random = memory.readRandom
  discard random.below(3) # the original draws one for nothing
  var live = memory.readBook
  let nationsByName = live.book.index(nations)
  for entry in computer.readOfficial("exnmes.txt").readExtraNames:
    let nation = nationsByName.find(entry.country)
    if nation.isNone: continue
    if entry.firstName != "": discard live.book.share(entry.firstName, firstNames, nation.get)
    if entry.familyName != "": discard live.book.share(entry.familyName, familyNames, nation.get)
  computer.writeBook(live)
  memory.writeRandom(random)

proc loadCommentary*(computer: Computer) =
  ## The sentences for the matches, which the original keeps among the names.
  let memory = computer.memory
  let sentences = computer.readOfficial("eng_mtch.txt").readCommentary
  var live = memory.readBook
  for sentence in sentences: discard live.book.share(sentence, places, 0)
  computer.writeBook(live)
  for number, sentence in sentences:
    memory.write(commentaryAt.listed + Address(4 * number), live.find(sentence, places))
  memory.write(commentaryCount.listed, int16(sentences.len))
