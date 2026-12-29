## Which managers of the database come into a new game, and what their careers were.

import std/[options, sequtils, tables]
import ../[games, lists, name_book, random, teams]
import ../competitions/competition_ranks
import ../players/careers
import ../transfers/transfers
import entries

# --- Manager intake ---
# Which managers of the database come into a new game, and how their clubs judge them.

const
  mostManagers = 380 ## of the computer, with as many leagues as the original can have
  managersPerLeague = 50 ## for each one more
  usualConfidence = 5000
  aYear = 12 ## months: nobody knows how long the others were there
  matchesToProve: array[bool, int] = [40, 5] ## of a new manager, for a club and for a country

type
  Boss = object
    ## Somebody who comes into the game, and where he works.
    place*: int ## in the database
    nation*: ClubId
    favoriteClub*, club*, nationalTeam*: Option[ClubId]
    reputation: int

func findClub(index: NameIndex; name: string; unknownClub: ClubId): Option[ClubId] =
  let club = index.findTeam(name)
  if club != some(unknownClub): club else: none(ClubId)

func listBosses(entries: seq[ManagerEntry]; nations, clubs: NameIndex;
                unknownClub: ClubId): seq[Boss] =
  result = @[]
  for place, entry in entries:
    result.add Boss(place: place, nation: nations.findNation(entry.country),
                    favoriteClub: some(clubs.findTeam(entry.favoriteClub).get(unknownClub)),
                    club: clubs.findClub(entry.club, unknownClub),
                    nationalTeam: nations.findTeam(entry.nationalTeam),
                    reputation: entry.manager.reputation)

func isPlayed(game: Game; team: Option[ClubId]): bool = team.isSome and game.isPlayed(team.get)

func isWanted(game: Game; boss: Boss; round: range[1 .. 4]; random: var Random): bool =
  ## Each round takes some of those that the ones before have left.
  case round
  of 1:
    game.isPlayed(boss.nationalTeam) or
      boss.club.isSome and game.isPlayed(game.clubs[boss.club.get].nation)
  of 2: game.isPlayed(boss.nation) or game.isPlayed(boss.favoriteClub)
  of 3: boss.reputation > 100 + random.below(50)
  of 4: not random.isOneIn(2)

func chooseManagers*(entries: seq[ManagerEntry]; game: Game; nations, clubs: NameIndex;
                     unknownClub: ClubId; random: var Random): seq[Boss] =
  ## Those that come into the game, in the order of the database.
  let bosses = entries.listBosses(nations, clubs, unknownClub)
  let ranking = rankBySwapping(bosses.mapIt(Natural(max(0, it.reputation))))
  var isTaken = newSeq[bool](bosses.len)
  let wanted = mostManagers + managersPerLeague * max(0, game.countLeagues - leaguesInOriginal)
  var count = 0
  for round in 1 .. 4:
    for place in ranking:
      if count == wanted: break
      if game.isWanted(bosses[place], round, random) and not isTaken[place]:
        isTaken[place] = true
        inc count
  result = @[]
  for boss in bosses:
    if isTaken[boss.place]: result.add boss

func shareNames*(book: var NameBook; manager: var Manager; nation: ClubId) =
  manager.firstName = book.share(manager.firstName, firstNames, int(nation))
  manager.secondName = book.share(manager.secondName, familyNames, int(nation))

func takeIn*(entry: ManagerEntry; boss: Boss; game: Game): Manager =
  ## The manager as he comes into the game.
  result = entry.manager
  result.nation = some(boss.nation)
  result.favoriteClub = boss.favoriteClub
  result.club = boss.club
  if boss.club.isSome and game.clubs[boss.club.get].isUnder21: result.club = none(ClubId)
  result.nationalTeam = boss.nationalTeam

func hire(team: var Club; id: ManagerId; entry: ManagerEntry; firstSeason: int;
          mixesUpDates: bool) =
  ## Let a team have its manager. One who came this year has some matches before he is judged. The
  ## original looked for a club at the day when the manager took over a country, and the other way
  ## round.
  let isCountry = team.isNational
  let joined = if isCountry != mixesUpDates: entry.joinedNationalTeam else: entry.joinedClub
  let isNew = joined.isSome and joined.get.year == firstSeason
  team.manager = some(id)
  team.monthsInCharge = if isNew: 0 else: aYear
  team.matchesToProve = if isNew: matchesToProve[isCountry] else: 0
  team.confidence = if entry.confidence in 1 .. mostConfidence: entry.confidence
                    else: usualConfidence

func findSelf(manager: Manager; players: List[PlayerId, Player]): Option[PlayerId] =
  ## The player that a manager is too, if there is one of his name and country, and no other.
  result = none(PlayerId)
  for id, player in players:
    if player.nation == manager.nation and
        toCapitals(player.firstName) == toCapitals(manager.firstName) and
        toCapitals(player.secondName) == toCapitals(manager.secondName):
      if result.isSome: return none(PlayerId)
      result = some(id)

func employ*(game: var Game; id: ManagerId; entry: ManagerEntry; mixesUpDates: bool) =
  ## Let everybody know of a manager who came into the game.
  template manager: untyped = game.managers[id]
  let team = if manager.club.isSome: manager.club else: manager.nationalTeam
  if team.isSome: game.clubs[team.get].hire(id, entry, game.firstSeason, mixesUpDates)
  if entry.isPlaying:
    manager.player = manager.findSelf(game.players)
    if manager.player.isSome: game.players[manager.player.get].manager = some(id)

# --- Career intake ---
# Whom the past careers belong to that a new game begins with.

type
  Reader* = object
    ## What it takes to find those that a career is about.
    nations*, clubs*: NameIndex
    unknownClub*: ClubId
    keepsWrongYears: bool
    season: DatabaseSeason
    players: Table[string, seq[PlayerId]] ## by their names, in capitals
    isKnown: seq[bool] ## for each player, whether his career was found

func newReader*(game: Game; nations, clubs: NameIndex; unknownClub: ClubId;
                season: DatabaseSeason; losesSingleNames, keepsWrongYears: bool): Reader =
  ## The careers have a comma behind a name such as `Juninho` too. The original did not expect that,
  ## and so did not find those who have no first name. It also believes every year.
  result = Reader(nations: nations, clubs: clubs, unknownClub: unknownClub,
                  season: season, keepsWrongYears: keepsWrongYears,
                  isKnown: newSeq[bool](game.players.len))
  for id, player in game.players:
    let divider = if player.firstName == "" and losesSingleNames: "" else: ","
    result.players.mgetOrPut(toCapitals(player.secondName & divider & player.firstName)).add id

func findTeam(reader: Reader; name: string): ClubId =
  ## A club, or a national team.
  let club = reader.clubs.findTeam(name).get(reader.unknownClub)
  if club != reader.unknownClub: club
  else: reader.nations.findTeam(name).get(reader.unknownClub)

func readCareer(reader: Reader; spells: seq[Spell]): Career =
  ## The seasons with the clubs of this game. Those before the first club that has a name are lost.
  result = @[]
  var club = none(ClubId)
  for spell in spells:
    if spell.club != "": club = some(reader.findTeam(spell.club))
    if club.isNone: continue
    var season = CareerSeason(year: spell.year, club: club, isArrival: spell.isOnLoan)
    if spell.isOnLoan: season.arrival.kind = onLoan
    season.record = PlayingRecord(games: spell.games, goals: spell.goals)
    result.insert season
  if not reader.keepsWrongYears: result.correctYears(reader.season.first)

func findPlayer(reader: Reader; game: Game; entry: CareerEntry;
                lastClub: ClubId): Option[PlayerId] =
  ## The last one of that name who fits. If there is none with the same birthday and club, it may be
  ## another day for those who play abroad, and another club for somebody from the same country. In
  ## another season than that of 1997, this would be somebody else with the same name.
  let nation = reader.nations.findTeam(entry.country)
  result = none(PlayerId)
  for isStrict in [true, false]:
    if not isStrict and reader.season != usualSeason: return
    for id in reader.players.getOrDefault(entry.name.toCapitals):
      template player: untyped = game.players[id]
      let club = player.club.get
      let country = game.clubs[club].nation
      let isAbroad = club == reader.unknownClub or not game.isBritish(country)
      let isSameDay = player.born.day == 0 or some(player.born) == entry.born
      let isSameTeam = club == lastClub or not isStrict and nation == player.nation
      if not reader.isKnown[int(id)] and isSameTeam and (isSameDay or not isStrict and isAbroad):
        result = some(id)
    if result.isSome: return

func take*(reader: var Reader; game: var Game;
           entry: CareerEntry): Option[tuple[id: PlayerId; career: Career]] =
  ## Find out whose career it is, if he is in the game, and learn what else it says of him.
  let career = reader.readCareer(entry.spells)
  if career.len == 0: return
  let id = reader.findPlayer(game, entry, career[0].club.get)
  if id.isNone: return
  reader.isKnown[int(id.get)] = true
  template player: untyped = game.players[id.get]
  if entry.born.isSome: player.born = entry.born.get
  if entry.caps > 0 and entry.caps >= player.caps:
    player.caps = entry.caps
    player.goals = entry.goals
  some((id.get, career))
