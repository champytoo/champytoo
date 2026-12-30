## The games that the original has saved in a folder of the player's, made into ChampyToo's own.

import std/[algorithm, options, os, sequtils, strutils, sugar, tables]
import ../io/[databases, game_files, official_databases, texts]
import ../sim/[calendar, random, teams]
import ../sim/competitions/group_stages
import ../sim/countries/tournaments
import ../sim/start/[entries, first_day, team_intake]
import ../sim/transfers/wages
import ../ui/[languages, menus]
import ../world/[creation, game_store, guests, landmarks, new_people, record_books, soundness,
                  worlds]
import older_games, original_memory, sentences, stored_games, world_reader
import ../sim/games except Table
from ../sim/managers/boards import mendTrials

# --- Names of the slots ---
# They are in the file where the original keeps them all.

const slotNameSize* = 0x50

func slotNameIn(index: string; slot: int): string =
  ## The name of a slot, or none if the file is too short for it.
  let start = (slot - 1) * slotNameSize
  if index.len < start + slotNameSize: return
  let name = index[start ..< start + slotNameSize]
  name[0 ..< max(0, name.find('\0'))]

# --- Facts that are missing ---
# Version 2.81 of the original does not know them yet, and its predecessors know even less. For a
# game that one of them has saved they are made up here, or found out from others.

func namePeoples(game: var Game; entries: seq[TeamEntry]) =
  ## What the people of a country are called, such as "Italian", as in the database of ChampyToo.
  ## Clubs have their own name there.
  const otherNames = {"Netherlands": "Holland", "FYR Macedonia": "Macedonia",
                      "Gambia": "The Gambia", "Bosnia-Herzegovina": "Bosnia"}
    ## in 95/96 or 96/97
  var peoples: tables.Table[string, string]
  for entry in entries: peoples[entry.team.longName] = entry.team.nationality
  for (name, before) in otherNames:
    if name in peoples: peoples[before] = peoples[name]
  for club in game.clubs.items.mitems:
    club.nationality = peoples.getOrDefault(club.longName, club.longName)

func limitWages(game: var Game) =
  ## The most that each club pays a player: what it can afford, to which version 2.93 comes closer
  ## every day.
  for id in game.clubs.ids:
    if game.isReal(id) and not game.isNational(id):
      game.clubs[id].wageLimit = game.affordableWage(id, table = none(TablePlace), kept = {})

func countSuitors(game: var Game) =
  ## How many clubs have each player on their shortlist, which its predecessors lost count of.
  for player in game.players.items.mitems: player.suitors = 0
  for club in game.clubs.items:
    for player in club.shortlist.mapIt(it.player).deduplicate:
      if player.isSome: inc game.players[player.get].suitors

proc noteDearestTransfers(world: World) =
  ## The dearest ones of each country and of the world, of which nobody kept a list then: they are
  ## among those of the clubs. A club that has not bought anybody yet gets the usual price.
  template game: untyped = world.game
  for id in game.clubs.ids:
    if game.clubs[id].isNational: continue
    var (season, best) = (game.clubs[id].dearestPurchase, world.readBest(id).dearestPurchase)
    (season.newClub, best.newClub) = (some(id), some(id))
    let country = game.clubs[id].nation
    if country.isSome:
      if season.fee > game.clubs[country.get].dearestPurchase.fee:
        game.clubs[country.get].dearestPurchase = season
      if best.fee > game.clubs[country.get].transferRecord:
        world.clubAnnals[country.get].best.dearestPurchase = best
        world.clubAnnals[country.get].leaveToClub
        game.clubs[country.get].transferRecord = best.fee
    if best.fee > game.dearestTransfer.fee: game.dearestTransfer = best
  for id in game.clubs.ids: game.guessRecord(id)

# --- Competitions of 95/96 ---
# Two of them were given up: the Anglo-Italian Cup, and a playoff for the last place at a European
# Championship. Nobody would draw their next rounds.

const givenUp = ["AIC", "EQP"] ## by their codes

proc callOff(world: World; cup: CompetitionId) =
  ## End a competition at once. Its matches stay that were played, and who has won it before.
  template campaign: untyped = world.campaigns[cup]
  template facts: untyped = world.game.competitions[cup]
  campaign.entrants.setLen(0)
  campaign.draw.setLen(0)
  campaign.seeds.setLen(0)
  campaign.entered = 0
  for table in campaign.tables.mitems: table.lines.setLen(0)
  (facts.teamsLeft, facts.currentRound, facts.lastMatch) = (0, 0, none(Date))
  let fixtures = collect:
    for month in world.calendar.days:
      for day in month:
        for fixture in day.fixtures:
          if fixture.competition == cup and not fixture.isPlayed: fixture
  for fixture in fixtures.reversed: # as the last one of a day takes the place of who goes
    world.calendar.remove(fixture.date, fixture.place)

proc settlePlayoffs(world: World; plan: FinalsPlan) =
  ## If countries still have to play for the last places at a tournament, the better half of them
  ## gets those, and the finals are drawn on the next day. 97/98 has other rules for who plays. The
  ## tables still say who had to play when the finals have been drawn, and for long after them.
  const second = 1
  template game: untyped = world.game
  let (qualifiers, finals) = (game.famous[plan.qualifiers], game.famous[plan.cup])
  let isDrawn = world.campaigns[finals].draw.len > 0 or game.competitions[finals].currentRound > 0
  if game.season.inFourYears != plan.season or isDrawn: return
  template lineOf(group: int): untyped = world.campaigns[qualifiers].tables[group].lines[second]
  var waiting: seq[int]
  for group, table in world.campaigns[qualifiers].tables:
    if table.lines.len > second and group.lineOf.fate == inPlayoffs: waiting.add group
  if waiting.len == 0: return
  let best = waiting.mapIt(it.lineOf).findExtremes(
    GroupPlan(seconds: bestGoOn, secondsCounted: waiting.len div 2),
    game.competitions[qualifiers].countsDifference)
  for i, group in waiting: group.lineOf.fate = if i in best: goesUp else: cannotGoUp
  if plan.lastBefore != plan.qualifiers: world.callOff(game.famous[plan.lastBefore])
  game.competitions[game.famous[plan.lastBefore]].lastMatch = game.today

proc giveUpCompetitions(world: World) =
  for plan in [worldCupPlan, europeanChampionshipPlan]: world.settlePlayoffs(plan)
  for id, competition in world.game.competitions:
    if competition.code in givenUp: world.callOff(id)

func forgetOthers(manager: var Manager) =
  ## 95/96 linked everybody who plays the game to the first player and to the first club, which is
  ## not a real one.
  const nowhere = some(ClubId(0))
  manager.player = none(PlayerId)
  if manager.favoriteClub == nowhere: manager.favoriteClub = none(ClubId)
  if manager.lastClub == nowhere: manager.lastClub = none(ClubId)
  if manager.lastNationalTeam == nowhere: manager.lastNationalTeam = none(ClubId)

proc addMissingFacts(world: World; version: GameVersion; entries: seq[TeamEntry]) =
  ## `entries` are the teams of the database.
  const leastFollowing = 1 # as in the database of 97/98
  if version == latest.version: return
  template game: untyped = world.game
  game.namePeoples(entries)
  game.limitWages
  if version notin formerVersions: return
  world.addYoungMatches
  for player in game.players.items.mitems: player.hasWorkPermit = true # nobody needed one
  for club in game.clubs.items.mitems: # A few had no fans then, and so nobody at their matches.
    club.following = max(club.following, leastFollowing)
  for manager in game.managers.items.mitems:
    manager.personality = world.random.below(personalities)
  game.countSuitors
  world.noteDearestTransfers
  world.names.addOtherNames
  if version != version9596: return
  for club in game.clubs.items.mitems:
    if club.continent.isSome: club.developed = club.guessDevelopment
  for human in game.humans.items: game.managers[human.manager].forgetOthers
  world.giveUpCompetitions

# --- Importing a game ---
# Nothing of the original runs for it.

proc importGame*(read: FileReader; commentary: string; random: Random;
                 mixesUpClubs = false; keepsWrongYears = false): World =
  ## `commentary` is the file with the sentences for the matches, which the original keeps among the
  ## names. A saved game does not have the state of the random numbers: it goes on with these.
  ## The last two are for a comparison with the original.
  let memory = newOriginalMemory()
  memory.restore(read)
  memory.loadCommentary(commentary)
  var histories: Histories
  for file, contents in histories.mpairs: contents = read($file)
  result = memory.readWorld(histories)
  result.random = random
  result.game.mendTrials
  result.addStandIns
  result.game.findTeams(result.names, mixesUpClubs)
  if not keepsWrongYears:
    for annals in result.playerAnnals.items.mitems: annals.career.correctYears(result.game.season)
  result.game.offeredClub = none(ClubId)
  result.lastSave = result.game.today
  result.forgetGuests # they are gone when the game is saved, but not their numbers

# --- Games in a folder ---
# Nothing is ever written there, and any file can be damaged or something else altogether.

type OriginalGame* = object
  ## A game that one of the original's programs has saved.
  program*: OriginalProgram
  version*: Option[GameVersion] ## none if it is another one, whose games nobody can read
  slot*: int
  name*: string ## as the player called it
  date*: Option[Date] ## the day in the game, if it can be told

const
  mostBytes = 64 * 1024 * 1024 ## The largest file of the original has a quarter of that.
  indexNames: array[OriginalProgram, string] = ["gamess16.idx", "gamess8.idx", "games.idx"]

proc fail(text: string) {.noreturn.} = raise newException(SavedGameError, text)

proc failAsDamaged() {.noreturn.} = fail tr"This saved game is damaged."

proc failAsUnreadable(file: string) {.noreturn.} =
  fail tr("The file {file} cannot be read.", file = file.toUpperAscii)

proc readWhole(files: GameFiles; name: string): string =
  ## The contents of a file.
  let path = files.findPath(name)
  if path.isNone:
    fail tr("This saved game is not complete. There is no file {file}.", file = name.toUpperAscii)
  result = ""
  try:
    if getFileSize(path.get) > mostBytes: failAsDamaged()
    result = readFile(path.get)
  except OSError, IOError: failAsUnreadable(name)

proc readCommentary(official: ReadOfficial): string =
  try: official(commentaryFile)
  except IOError: failAsUnreadable(commentaryFile)

proc readTeams(official: ReadOfficial): seq[TeamEntry] =
  ## The teams of ChampyToo's own database.
  try: official(teamFile).readAnyDatabase.readTeams
  except IOError, DatabaseError: failAsUnreadable(teamFile)

proc readSlotName(files: GameFiles; game: OriginalGame): string =
  ## What the player called a game, if the file with the names is there.
  try: result = files.readWhole(indexNames[game.program]).slotNameIn(game.slot).decode
  except SavedGameError: discard
  if result == "": result = tr("Game #{slot}", slot = game.slot)

proc listOriginalGames*(folder: string): seq[OriginalGame] =
  ## Whether a game can be read only shows when somebody wants it.
  let files = openGameFiles(folder)
  result = @[]
  for program in OriginalProgram:
    for slot in 1 .. slotsPerPage: # the original has one page of them
      let facts = factsFile.nameIn(slot, program)
      if files.findPath(facts).isNone: continue
      var game = OriginalGame(program: program, slot: slot)
      game.name = files.readSlotName(game)
      try:
        let contents = files.readWhole(facts)
        (game.version, game.date) = (contents.findVersion(program), contents.readDate)
      except SavedGameError: discard # so it is not known
      result.add game

proc readOriginalGame*(folder: string; game: OriginalGame; official: ReadOfficial;
                       random: Random): World =
  ## One of these games, which goes on with these random numbers. `official` gives the files that
  ## ChampyToo comes with. Raises a `SavedGameError` if the game is no good.
  let files = openGameFiles(folder)
  let version = files.readWhole(factsFile.nameIn(game.slot, game.program)).findVersion(game.program)
  if version.isNone:
    fail tr("This game was not saved by CM2 95/96 or 96/97, or by version 2.81 or 2.93 of CM2 " &
            "97/98. Others cannot be imported.")
  let format = SaveFormat(program: game.program, version: version.get)
  try:
    result = importGame(proc (file: string): string =
                          files.readWhole(file.nameIn(game.slot, game.program))
                            .toLatest(file, format),
                        official.readCommentary, random)
    result.addMissingFacts(format.version, official.readTeams)
    result.plan.waitsForPlayer = true # on the main menu, where they saved it
  except SavedGameError: raise
  except CatchableError, Defect: failAsDamaged() # Some number in it is one that cannot be.
  if result.findFault != "": failAsDamaged()
