## Players who are not in the database: their names, what they can do, and when they come up.

import std/options
import ../[clubs, games, lists, random, teams]
import ../teams/squads
import injuries

# --- New names ---
# Names for players who come up without being in the database: which ones a country has to offer.

type
  NameKind* = enum
    otherName, firstName, familyName
  KnownName* = object
    ## One of the names in the table of all names of the game.
    kind*: NameKind
    nation*: Option[ClubId] ## where people are called so
    people*: int ## how many are called so
  Home* = object
    ## What part of the world a country is in.
    region*: int
    continent*: int ## by its number
  Kinship* = enum
    ## How much alike two countries are.
    same, sameRegion, sameContinent, foreign

const
  enoughNames = 50
  repeatOdds = 8 ## one family name in so many can be there twice

func findKinship*(homes: openArray[Home]; one, other: ClubId): Kinship =
  template home(id: ClubId): Home = homes[int(id)]
  if one == other: same
  elif one.home.region == other.home.region: sameRegion
  elif one.home.continent == other.home.continent: sameContinent
  else: foreign

func beginNames*(start: int; kind: NameKind; personality: int): Random =
  ## The generator that decides where a list of names begins, which is the same each time.
  Random(state: uint32(start + ord(kind) + personality * personalities))

func sortByKinship(names: openArray[KnownName]; homes: openArray[Home]; nation: ClubId;
                   kind: NameKind; start: int): array[Kinship, seq[int]] =
  ## The places of the names of a kind, beginning somewhere in the table. There are many thousands
  ## of names from abroad, so these are only as many as anybody can need.
  result = default(array[Kinship, seq[int]])
  for i in 0 ..< names.len:
    let place = if start + i < names.len: start + i else: start + i - names.len
    let name = names[place]
    if name.kind != kind or name.nation.isNone: continue
    let kinship = homes.findKinship(nation, name.nation.get)
    if kinship == same or result[kinship].len < enoughNames: result[kinship].add place

func listNames*(names: openArray[KnownName]; homes: openArray[Home]; nation: ClubId;
                kind: NameKind; random: var Random): seq[int] =
  ## The names of a kind that a new player from this country could have, by their places in the
  ## table. Its own names are there twice; those of other countries only if it has too few.
  let places = names.sortByKinship(homes, nation, kind, start = random.below(names.len))
  var isTaken = newSeq[bool](names.len)
  result = @[]
  for wanted in [same, same, sameRegion, sameContinent, foreign]:
    for place in places[wanted]:
      if wanted != same and result.len >= enoughNames: break
      if isTaken[place]: continue
      result.add place
      if random.below(repeatOdds) > 0 and kind == familyName: isTaken[place] = true

# --- New players ---
# Players who are made up for a team that has too few. Each is like a real one, with another name.

type
  NameChoice* = object
    ## What new players of a team can be called, by the places in the table of names.
    first*, family*: seq[int]
  Spelling* = proc (place: int): string {.noSideEffect.}
    ## How a name of the table is written.
  NewPlayer* = object
    ## What makes him differ from the player that he is like.
    id*, model*: PlayerId
    firstName*, familyName*: int ## places in the table of names
    nation*: ClubId
    club*: ClubId
    born*: Date
    ability*, potential*: int
    bigOccasion*, consistency*: int

const
  nameDraws = 3
  youngAge = 16
  mostYears = 5 ## that a young player can be older, and one more
  mostAbility = 200
  mostReputation = 50
  mostSkill = 20
  skillLuck = 5
  freshForm = 63

func drawName(places: seq[int]; names: openArray[KnownName]; random: var Random): int =
  ## One of a few names, more likely one that many people have.
  var most = -1
  result = 0
  for i in 1 .. nameDraws:
    let place = places[random.below(places.len)]
    let weight = random.below(names[place].people + 1)
    if weight > most: (result, most) = (place, weight)

func listSomeNames*(names: openArray[KnownName]; homes: openArray[Home]; nation: ClubId;
                    personality: int; kind: NameKind; random: var Random): seq[int] =
  ## The names that a newcomer could have. Where the list begins depends on luck and on the country,
  ## with its `personality`.
  const starts = 100
  var own = beginNames(random.below(starts), kind, personality)
  listNames(names, homes, nation, kind, own)

func drawNames*(choice: NameChoice; names: openArray[KnownName]; spell: Spelling;
               random: var Random): tuple[first, family: int] =
  ## A first name and another family name.
  result.first = choice.first.drawName(names, random)
  result.family = choice.family.drawName(names, random)
  while spell(result.family) == spell(result.first):
    result.family = choice.family.drawName(names, random)

func drawYoungBirth(born, today: Date; random: var Random): Date =
  ## The date of birth of somebody else, some years later if that is needed to be young.
  result = born
  while result.yearsUntil(today) > youngAge + random.below(mostYears): inc result.year

func drawClubAbility(game: Game; id: ClubId; random: var Random): int =
  ## How good a new player of a club is.
  let nation = game.clubs[id].nation
  if game.isBelowDivisions(id):
    if nation == some(game.leagues[italy].nations[0]): random.below(81)
    elif nation == game.specialNations[theEnglish]:
      let best = random.below(101)
      best - random.below(21)
    else: random.below(31) - 50
  elif game.isPlayed(id): 1
  else: game.clubs[id].standing - 20

func drawAbility(game: Game; id: ClubId; random: var Random): int =
  ## How good a new player of a team is.
  template club: untyped = game.clubs[id]
  if not club.isNational: game.drawClubAbility(id, random)
  elif club.isUnder21: club.standing - random.below(120)
  else: club.standing

func drawSkill(ability: int; random: var Random): int =
  ## A skill about as good as the player.
  let better = random.below(skillLuck)
  max(1, min(mostSkill, ability div 10 + better - random.below(skillLuck)))

func homeOf*(game: Game; id: ClubId): ClubId =
  ## The country that new players of a team are from. For a national team it is the team itself.
  if game.isNational(id): id else: game.clubs[id].nation.get

func makeUp*(game: Game; id, model: PlayerId; club: ClubId; isYoung: bool; choice: NameChoice;
             names: openArray[KnownName]; spell: Spelling): NewPlayer =
  ## A new player for a team. The same team always gets the same one from the same model.
  template team: untyped = game.clubs[club]
  template player: untyped = game.players[model]
  var random = Random(state: uint32(team.personality * personalities + player.aging))
  result = NewPlayer(id: id, model: model, nation: game.homeOf(club), club: club)
  (result.firstName, result.familyName) = choice.drawNames(names, spell, random)
  result.born = if isYoung: player.born.drawYoungBirth(game.today.get, random) else: player.born
  result.ability = game.drawAbility(club, random)
  result.potential = min(mostAbility, result.ability +
                         (if team.isNational: random.below(50) else: 0))
  result.bigOccasion = result.ability.drawSkill(random)
  result.consistency = result.ability.drawSkill(random)

func change*(newPlayer: NewPlayer; player: var Player) =
  ## Turn a copy of the model into the new player, who has done nothing yet.
  player.nation = some(newPlayer.nation)
  player.club = some(newPlayer.club)
  player.born = newPlayer.born
  (player.caps, player.goals) = (0, 0)
  player.ability = newPlayer.ability
  player.potential = newPlayer.potential
  player.reputation = min(mostReputation, newPlayer.ability)
  (player.usualLevel, player.level) = (newPlayer.ability, newPlayer.ability)
  player.attributes[bigOccasion] = newPlayer.bigOccasion
  player.attributes[consistency] = newPlayer.consistency
  player.isMarked = false
  player.isMadeUp = true
  player.callUp = notCalledUp
  player.isContractOver = false
  player.transferStatus = undecided
  player.hasWorkPermit = true
  player.isOnLoan = false
  player.injury = noInjury
  player.daysInjured = 0
  (player.form, player.nationalForm) = (freshForm, freshForm)
  player.season = PlayingRecord()
  player.domesticSeason = PlayingRecord()
  player.europeanSeason = PlayingRecord()
  player.nationalSeason = PlayingRecord()
  reset player.lastPlaces

# --- Newcomers ---
# Young players who come up in the place of those who have retired.
#
# The newcomer takes over the number of the one before him, and with it what that one was born
# with: his country, his places in the team and what he can become.

const
  adult = 19 ## who has no club then looks for one, and is no schoolboy
  youngest = 16
  searchLength = 301 ## clubs

type Search = enum
  ## Where a newcomer looks for a club, one after the other. The first search is always in vain.
  nowhere, inOwnCountry, inRegion

func leaveTeams*(game: var Game; id: PlayerId) =
  ## Nobody counts on a retired player any more: his club, his country, and himself as a manager.
  template player: untyped = game.players[id]
  let (club, nation) = (player.club.get, player.nation.get)
  (player.caps, player.goals) = (0, 0)
  player.callUp = notCalledUp
  for team in [club, nation]:
    game.clubs[team].takeOffShirt(id)
    game.clubs[team].leaveSquad(id)
  game.rateSquad(club)
  if player.manager.isSome: game.managers[player.manager.get].player = none(PlayerId)
  player.manager = none(ManagerId)
  player.settled = 0

func drawBirth*(game: Game; id: PlayerId; playerCount: int; random: var Random): Date =
  ## When a newcomer was born, in the same month as any of so many players. Where leagues are played
  ## he is about 18. Elsewhere he is the younger the older the player before him was.
  template player: untyped = game.players[id]
  let today = game.today.get
  let age = if game.isPlayed(player.nation.get): 17 + random.below(5)
            else: 56 - player.age(today)
  result.year = today.year - age
  result.month = game.players[PlayerId(random.below(playerCount))].born.month
  result.day = random.below(monthDays(result.year, result.month)) + 1
  while result.yearsUntil(today) < youngest: dec result.year

func isFound(game: Game; club, nation: ClubId; search: Search): bool =
  let country = game.clubs[club].nation
  case search
  of nowhere: false
  of inOwnCountry: country == some(nation)
  of inRegion: country.isSome and game.clubs[country.get].region == game.clubs[nation].region

func isPossible(game: Game; club: ClubId; random: var Random): bool =
  ## Is it a club outside of the leagues that are played, with room for a newcomer?
  not game.isNational(club) and not game.isPlayed(club) and game.isReal(club) and
    game.clubs[club].squadSize < fullSquad - random.below(20)

func findClub(game: Game; nation: ClubId; random: var Random): ClubId =
  ## The best of some clubs that happen to be looking for somebody.
  for search in Search:
    var best = none(ClubId)
    for time in 1 .. searchLength:
      let club = ClubId(random.below(game.clubs.len))
      if not game.isPossible(club, random): continue
      if best.isSome and game.clubs[club].standing <= game.clubs[best.get].standing: continue
      if game.isFound(club, nation, search): best = some(club)
    if best.isSome: return best.get
  game.minorTeam.get

func looksForClub(game: Game; nation: ClubId; random: var Random): bool =
  ## Does a newcomer wait for one of the leagues that are played? All do from countries that have
  ## them, and many from the neighbours of England and Scotland.
  let (english, scottish) = (game.leagues[england], game.leagues[scotland])
  game.isPlayed(nation) or
    english.isPlayed and nation == scottish.nations[0] and random.isOneIn(2) or
    scottish.isPlayed and nation in english.nations[2 .. 3] and random.isOneIn(3)

func joinFirstClub*(game: var Game; id: PlayerId; random: var Random) =
  ## Find the first club of a newcomer.
  template player: untyped = game.players[id]
  let nation = player.nation.get
  if game.looksForClub(nation, random):
    player.club = if player.age(game.today.get) < adult: game.schoolboy else: game.freeTransfer
  else:
    let club = game.findClub(nation, random)
    player.club = some(club)
    game.enterSquad(club, id)
  game.rateSquad(player.club.get)

func hasContract*(game: Game; club: ClubId): bool =
  ## Does a newcomer sign one there? Those without a club do not, but with an unknown club they do.
  some(club) notin [game.schoolboy, game.freeTransfer, game.nonLeague, game.retired]

func forgetPast*(game: Game; player: var Player) =
  ## A newcomer has done nothing yet, and nobody knows him.
  player.ability = 0
  player.reputation = 0
  player.isContractOver = true
  player.askingPrice = 0
  player.isPriceFixed = false
  player.refusedOffer = 0
  player.transferStatus = if player.club in [game.schoolboy, game.freeTransfer]: released
                          else: undecided
  player.isOnLoan = false
  player.weakSpot = noInjury
  player.daysInjured = 0
  player.endsCareer = false
  for ban in player.bans.mitems: ban.matches = 0
  player.season = PlayingRecord()
  player.domesticSeason = PlayingRecord()
  player.europeanSeason = PlayingRecord()
  player.nationalSeason = PlayingRecord()
