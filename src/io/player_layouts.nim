## Where the original keeps what in the record of a player, and in the contract that he has or
## is offered. See `records.nim` for the kinds of fields.

import std/options
import ../sim/[games, players]
import ../sim/players/habits
import ../sim/start/profiles
import records

func exchangePositions(record: Record; player: var (Player | Profile)) =
  ## How well he plays in each place and on each side, four to a byte.
  record.pair 0x17, 0, player.positions[goalkeeper]
  record.pair 0x17, 2, player.positions[sweeper]
  record.pair 0x17, 4, player.positions[defender]
  record.pair 0x17, 6, player.positions[anchor]
  record.pair 0x18, 0, player.positions[midfielder]
  record.pair 0x18, 2, player.positions[support]
  record.pair 0x18, 4, player.positions[attacker]
  record.pair 0x18, 6, player.sides[rightSide]
  record.pair 0x19, 0, player.sides[leftSide]
  record.pair 0x19, 2, player.sides[center]

func exchangeAttributes(record: Record; player: var (Player | Profile)) =
  ## In order, but for a byte that is something else.
  const morale = 0xED
  var offset = 0xEA
  for attribute in Attribute:
    if offset == morale: inc offset
    record.number offset, int8, player.attributes[attribute] # below 0 if it is not known
    inc offset
  record.number morale, int8, player.morale

func exchangePart(record: Record; offset: int; season: var PlayingRecord) =
  ## What he did in some matches of a season, but for the disciplinary points.
  record.number offset, int8, season.games
  record.number offset + 1, int8, season.goals
  record.number offset + 2, int8, season.assists
  record.number offset + 3, int16, season.ratingSum
  record.number offset + 5, int8, season.bestMan
  record.number offset + 6, int8, season.yellowCards
  record.number offset + 7, int8, season.redCards

func exchangeSeason*(record: Record; offset: int; season: var PlayingRecord) =
  record.exchangePart offset, season
  record.number offset + 8, int8, season.discipline

func exchangeHealth(record: Record; player: var Player) =
  ## What keeps him from playing, or from playing well.
  record.number 0xC5, int8, player.fitness
  record.number 0xC6, int16, player.condition
  record.flag 0xC8, player.isHurtInMatch
  record.choice 0xC9, player.injury
  record.choice 0xCA, player.weakSpot
  record.number 0xCB, int16, player.daysInjured
  record.flag 0xCD, player.endsCareer
  record.flag 0xCE, player.isInjuryKnown
  for kind, ban in player.bans.mpairs:
    let start = 0xCF + 9 * ord(kind)
    record.flag start, ban.isForPoints
    record.flag start + 1, ban.isForRedCard
    record.number start + 2, int8, ban.latest
    record.number start + 3, int8, ban.matches
    record.date start + 4, ban.start
    record.flag start + 7, ban.isOver
    record.flag start + 8, ban.isAnnounced

func exchange(record: Record; offset: int; places: var array[placeCount, PastPlace]) =
  ## Where he played in his last matches.
  for i, place in places.mpairs:
    record.number offset + 2 * i, int8, place.line
    record.choice offset + 2 * i + 1, place.column

func exchangeTerms(record: Record; start: int; bonuses: var set[Bonus];
                   clauses: var set[ReleaseClause]) =
  ## What a contract has besides the wage.
  for bonus in Bonus: record.member start + ord(bonus), bonus, bonuses
  for clause in ReleaseClause: record.member start + 5 + ord(clause), clause, clauses

func exchange*(record: Record; contract: var Contract; start = 0) =
  ## A contract that is somewhere in a record.
  record.amount start, contract.wage
  record.date start + 0x8, contract.joined
  record.date start + 0xB, contract.ends
  record.exchangeTerms start + 0xE, contract.bonuses, contract.clauses
  record.flag start + 0x18, contract.isOver

func exchangeOffer(record: Record; player: var Player) =
  ## The new contract that he is offered. When there is none, the last one stays there.
  var isOffered = player.offer.isSome
  record.flag 0x79, isOffered
  if isOffered:
    var offer = player.offer.get(Contract())
    record.exchange offer, 0x5F
    player.offer = some(offer)
  else: player.offer = none(Contract)

func exchangeContract(record: Record; player: var Player) =
  ## What binds him to his club, and what is to become of him.
  const due = 2 ## instead of 1 for a clause that has come true
  record.amount 0x44, player.wage
  record.dateOrMonth 0x4C, player.joined
  record.date 0x4F, player.contractEnds
  record.exchangeTerms 0x52, player.bonuses, player.clauses
  for clause in ReleaseClause: record.mark 0x57 + ord(clause), due, clause, player.dueClauses
  record.flag 0x5C, player.isContractOver
  record.number 0x5D, int8, player.daysOutOfContract
  record.flag 0x5E, player.hasExtended
  record.exchangeOffer player
  record.amount 0x7A, player.askingPrice
  record.amount 0x82, player.refusedOffer
  record.choice 0x8A, player.transferStatus
  record.number 0x8B, int8, player.suitors
  record.flag 0x8C, player.hasWorkPermit
  record.link 0xBF, player.loanClub
  record.choice 0xC1, player.loanUse
  record.flag 0xC2, player.isOnLoan
  record.number 0xC3, uint8, player.daysAfterLoan
  record.flag 0xC4, player.isPriceFixed

func exchangeBasics*(record: Record; player: var Player) =
  ## Where he is from and plays, how good he seems, and if he can play.
  record.link 0x8, player.nation
  record.link 0xF, player.club
  record.date 0x14, player.born
  record.exchangePositions player
  record.number 0x1E, int16, player.reputation
  record.number 0x20, int16, player.usualLevel
  record.flag 0x28, player.isMarked
  record.link 0xBF, player.loanClub
  record.flag 0xC2, player.isOnLoan
  record.number 0xCB, int16, player.daysInjured
  record.number 0x166, uint8, player.aging

func exchange*(record: Record; player: var Player) =
  ## All fields of a player but his names.
  record.link 0x8, player.nation
  record.number 0xA, uint8, player.caps
  record.number 0xC, uint8, player.goals
  record.choice 0xD, player.callUp
  record.number 0xE, int8, player.calledFor
  record.link 0xF, player.club
  record.link 0x11, player.manager
  record.number 0x13, int8, player.settled
  record.date 0x14, player.born
  record.exchangePositions player
  record.number 0x1A, int16, player.ability
  record.number 0x1C, int16, player.potential
  record.number 0x1E, int16, player.reputation
  record.number 0x20, int16, player.usualLevel
  record.number 0x22, int16, player.level
  record.number 0x24, int16, player.clubAdaptation
  record.number 0x26, int16, player.nationalAdaptation
  record.flag 0x28, player.isMarked
  record.exchangeContract player
  record.exchangeHealth player
  record.exchangeAttributes player
  record.exchangeSeason 0x102, player.season
  record.exchangeSeason 0x10B, player.domesticSeason
  record.exchangePart 0x114, player.europeanSeason
  record.exchangePart 0x11C, player.nationalSeason
  record.number 0x138, int8, player.form
  record.number 0x139, int8, player.nationalForm
  if not record.isWriting: # `Habits` are what a match changes
    record.exchange 0x13A, player.lastPlaces
  record.flag 0x162, player.isUnavailable
  record.number 0x163, int8, player.matchShirt
  record.number 0x166, uint8, player.aging
  record.number 0x167, uint8, player.schedule

func exchangeWishes*(record: Record; player: var Player) =
  ## Only what the clubs that buy and sell think of him, and he of that.
  record.flag 0x28, player.isMarked
  record.amount 0x7A, player.askingPrice
  record.amount 0x82, player.refusedOffer
  record.choice 0x8A, player.transferStatus
  record.number 0x8B, int8, player.suitors
  record.number 0xED, int8, player.morale

func exchange*(record: Record; profile: var Profile) =
  ## What a player is compared by, but for the region.
  record.link 0x8, profile.nation
  record.number 0x1A, int16, profile.ability
  record.number 0x1C, int16, profile.potential
  record.date 0x14, profile.born
  record.exchangePositions profile
  record.exchangeAttributes profile

func exchange*(record: Record; habits: var Habits) =
  ## His last matches, each kind of number in every other byte.
  for i in 0 ..< ratingCount:
    record.number 0x124 + 2 * i, int8, habits.ratings[forClub][i]
    record.number 0x125 + 2 * i, int8, habits.ratings[forCountry][i]
  record.exchange 0x13A, habits.places
