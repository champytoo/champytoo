## Players who are made up for a team that has too few. Each is like a real one, with another name.

import std/options
import ../[games, random, teams]
import injuries, new_names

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
