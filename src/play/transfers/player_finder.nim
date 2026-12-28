## Find the players that a search is for.

import std/[options, sequtils]
import ../../sim/[games, swap_sorting, teams]
import ../../sim/transfers/[search, shortlists]
import ../../ui/names
import scouting

type
  Search* = object
    team*: ClubId
    isShortlist*: bool ## look only at the players on the team's shortlist
    criteria*: Criteria
    words*: string ## that were typed last
    keepsWrongAges*: bool
  Candidate = object
    id: PlayerId
    measure: float
  Found* = object
    ## The players that a search has found. They are put in order only as far as they are looked at,
    ## since that takes longest when there are thousands.
    candidates: seq[Candidate]

func hasName(game: Game; player: Player; words: string): bool =
  ## Does his name, or that of his club or his country, begin with what was typed?
  template club: untyped = game.clubs[player.club.get]
  template nation: untyped = game.clubs[player.nation.get]
  var names = @[club.englishLongName, club.englishShortName]
  if player.nation.isSome: names.add [nation.englishLongName, nation.englishShortName]
  names.anyIt(it.startsLike(words)) or player.waysToWrite.anyIt(it.startsLike(words))

proc agrees(scouting: Scouting; id: PlayerId; place: WantedPlace): bool =
  ## Do those agree who have to be asked about a player from this place?
  case place
  of interestedAbroad: scouting.game.isNational(scouting.team) or scouting.wouldCome(id)
  of firstLeagueScout .. worldScout: scouting.advise(place.scout.get, id).isSome
  of basedAtHome, fromEuropeanUnion, basedAbroad, homePlayersAbroad, anywhere, homePlayers: true

proc canBeHad(scouting: Scouting; id: PlayerId): bool =
  ## Would his club let him go? After a no the original asks again. That never changes the answer,
  ## but it takes more luck, and he may get to know of it.
  result = scouting.isAvailable(id)
  if not result: discard scouting.isAvailable(id)

proc fits(search: Search; scouting: Scouting; id: PlayerId): bool =
  ## Is a player what the search is for? Values are partly chance, so the original's order matters.
  template game: untyped = scouting.game
  template player: untyped = scouting.game.players[id]
  template criteria: untyped = search.criteria
  game.isWanted(player, criteria, search.keepsWrongAges) and
    scouting.estimateValue(id) <= highestValues[criteria.value] and
    game.isFrom(search.team, player, criteria.place) and
    scouting.agrees(id, criteria.place) and
    (not criteria.onlyAvailable or scouting.canBeHad(id)) and
    (not criteria.onlyFit or player.daysInjured == 0) and
    (not criteria.hasWords or game.hasName(player, search.words)) and
    player.hasSkills(player.age(game.today.get), criteria.skills)

proc find*(search: Search; scouting: Scouting): Found =
  ## The players that a search finds. A team finds its own ones only by words, or once it has looked
  ## for some.
  template game: untyped = scouting.game
  result = Found()
  for id in scouting.game.players.ids:
    template player: untyped = scouting.game.players[id]
    if player.club == some(search.team) and search.words == "": continue
    if search.isShortlist and not game.isOnShortlist(id, search.team): continue
    if search.fits(scouting, id): result.candidates.add Candidate(id: id)
  for candidate in result.candidates.mitems:
    let order = search.criteria.order
    let value = if order == byValue: scouting.estimateValue(candidate.id) else: 0.0
    candidate.measure = game.measure(game.players[candidate.id], order, value)

func len*(found: Found): int = found.candidates.len

func list*(found: var Found; first, count: int): seq[PlayerId] =
  ## Up to `count` of them from a place on, the best first.
  let next = min(first + count, found.len)
  found.candidates.sortBySwapping(
    func (one, other: Candidate): bool = one.measure > other.measure, wanted = next)
  result = @[]
  for candidate in found.candidates.toOpenArray(first, next - 1): result.add candidate.id
