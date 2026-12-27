## Whom the past careers belong to that a new game begins with.

import std/[options, tables]
import careers, entries, games, name_book, teams, transfers

const possibleYears = 1901 .. 1997

type
  Reader* = object
    ## What it takes to find those that a career is about.
    nations*, clubs*: NameIndex
    unknownClub*: ClubId
    keepsWrongYears: bool
    players: Table[string, seq[PlayerId]] ## by their names, in capitals
    isKnown: seq[bool] ## for each player, whether his career was found

func newReader*(game: Game; nations, clubs: NameIndex; unknownClub: ClubId;
                losesSingleNames, keepsWrongYears: bool): Reader =
  ## The careers have a comma behind a name such as `Juninho` too. The original did not expect that,
  ## and so did not find those who have no first name. It also believes every year.
  result = Reader(nations: nations, clubs: clubs, unknownClub: unknownClub,
                  keepsWrongYears: keepsWrongYears,
                  isKnown: newSeq[bool](game.players.len))
  for id, player in game.players:
    let divider = if player.firstName == "" and losesSingleNames: "" else: ","
    result.players.mgetOrPut(toCapitals(player.secondName & divider & player.firstName)).add id

func findTeam(reader: Reader; name: string): ClubId =
  ## A club, or a national team.
  let club = reader.clubs.findTeam(name).get(reader.unknownClub)
  if club != reader.unknownClub: club
  else: reader.nations.findTeam(name).get(reader.unknownClub)

func yearOf(spell: Spell; before: Career): int =
  ## Three careers have a slip of the pen in the last season: 1900 or 2098.
  if spell.year in possibleYears or before.len == 0: spell.year else: before[0].year + 1

func readCareer(reader: Reader; spells: seq[Spell]): Career =
  ## The seasons with the clubs of this game. Those before the first club that has a name are lost.
  var club = none(ClubId)
  for spell in spells:
    if spell.club != "": club = some(reader.findTeam(spell.club))
    if club.isNone: continue
    let year = if reader.keepsWrongYears: spell.year else: spell.yearOf(result)
    var season = CareerSeason(year: year, club: club, isArrival: spell.isOnLoan)
    if spell.isOnLoan: season.arrival.kind = onLoan
    season.record = PlayingRecord(games: spell.games, goals: spell.goals)
    result.insert season
  if result.len > mostSeasons: result.setLen(mostSeasons)

func findPlayer(reader: Reader; game: Game; entry: CareerEntry;
                lastClub: ClubId): Option[PlayerId] =
  ## The last one of that name who fits. If there is none with the same birthday and club, it may be
  ## another day for those who play abroad, and another club for somebody from the same country.
  let nation = reader.nations.findTeam(entry.country)
  for isStrict in [true, false]:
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
           entry: CareerEntry): Option[tuple[id: PlayerId, career: Career]] =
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
