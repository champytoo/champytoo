## Where the original keeps what in its records. See `records.nim` for the kinds of fields.
##
## Most names come from the databases, whose files name their own fields.

import std/options
import ../sim/[careers, clubs, games, habits, matches, pitch, players, profiles, search_criteria,
    tables, transfers]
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
    record.number offset, uint8, player.attributes[attribute]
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

func exchangeSeason(record: Record; offset: int; season: var PlayingRecord) =
  record.exchangePart offset, season
  record.number offset + 8, int8, season.discipline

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
  ## What binds him to his club.
  record.amount 0x44, player.wage
  record.date 0x4C, player.joined
  record.date 0x4F, player.contractEnds
  record.exchangeTerms 0x52, player.bonuses, player.clauses
  record.flag 0x5C, player.isContractOver
  record.exchangeOffer player
  record.amount 0x7A, player.askingPrice
  record.amount 0x82, player.refusedOffer
  record.choice 0x8A, player.transferStatus
  record.number 0x8B, int8, player.suitors
  record.flag 0x8C, player.hasWorkPermit
  record.link 0xBF, player.loanClub
  record.choice 0xC1, player.loanUse
  record.flag 0xC2, player.isOnLoan
  record.flag 0xC4, player.isPriceFixed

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

func exchangePast(record: Record; offset: int; past: var PastPlace) =
  ## A line and a side, which goes from the left to the right.
  const sides = [leftSide, center, rightSide]
  var (line, side) = (int(past.line), sides.find(past.side))
  record.number offset, uint8, line
  record.number offset + 1, uint8, side
  past = PastPlace(line: line, side: sides[side])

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

func exchange*(record: Record; player: var Player) =
  ## All fields of a player but his names.
  record.link 0x8, player.nation
  record.number 0xA, uint8, player.caps
  record.number 0xC, uint8, player.goals
  record.choice 0xD, player.callUp
  record.link 0xF, player.club
  record.link 0x11, player.manager
  record.number 0x13, int8, player.settled
  record.date 0x14, player.born
  record.exchangePositions player
  record.number 0x1A, int16, player.ability
  record.number 0x1C, int16, player.potential
  record.number 0x1E, int16, player.reputation
  record.number 0x20, int16, player.usualLevel
  record.number 0x24, int16, player.clubTune
  record.number 0x26, int16, player.nationalTune
  record.number 0x22, int16, player.level
  record.flag 0x28, player.isMarked
  record.exchangeContract player
  record.exchangeHealth player
  record.amount 0x44, player.wage
  record.dateOrMonth 0x4C, player.joined
  record.date 0x4F, player.contractEnds
  record.exchangeTerms 0x52, player.bonuses, player.clauses
  record.flag 0x5C, player.isContractOver
  record.number 0x5D, int8, player.daysOutOfContract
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
  record.number 0xC5, int8, player.fitness
  record.number 0xC6, int16, player.condition
  record.number 0xCB, int16, player.daysInjured
  record.exchangeAttributes player
  record.exchangeSeason 0x102, player.season
  record.exchangeSeason 0x10B, player.domesticSeason
  record.exchangePart 0x114, player.europeanSeason
  record.exchangePart 0x11C, player.nationalSeason
  record.number 0x138, int8, player.form
  record.number 0x139, int8, player.nationalForm
  for i, past in player.lastPlaces.mpairs: record.exchangePast 0x13A + 2 * i, past
  record.flag 0x162, player.isUnavailable
  record.number 0x163, int8, player.matchShirt
  record.number 0x166, uint8, player.aging
  record.number 0x167, uint8, player.schedule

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
  for i, place in habits.places.mpairs:
    record.number 0x13A + 2 * i, int8, place.line
    record.choice 0x13B + 2 * i, place.column

func exchangeFeeOrigin*(record: Record; offset: int; arrival: var Arrival) =
  ## Who set the fee, where -1 stands for a player who was given in exchange.
  const (byClubs, byTribunal, inExchange) = (0, 1, -1)
  var origin = if arrival.isInExchange: inExchange
               elif arrival.isByTribunal: byTribunal
               else: byClubs
  record.number offset, int8, origin
  arrival.isInExchange = origin == inExchange
  arrival.isByTribunal = origin != byClubs

func exchange*(record: Record; season: var CareerSeason) =
  ## A season of a career. The year is counted from 1900.
  const firstYear = 1900
  var year = season.year - firstYear
  record.number 0x0, uint8, year
  season.year = firstYear + year
  record.link 0x1, season.club
  record.flag 0x3, season.isArrival
  record.choice 0x4, season.arrival.kind
  record.amount 0x5, season.arrival.fee
  record.exchangeFeeOrigin 0xD, season.arrival
  record.number 0xE, int8, season.arrival.exchanges
  record.exchangeSeason 0xF, season.record
  record.number 0x167, uint8, player.whim

func exchangeWishes*(record: Record; player: var Player) =
  ## Only what the clubs that buy and sell think of him, and he of that.
  record.flag 0x28, player.isMarked
  record.amount 0x7A, player.askingPrice
  record.amount 0x82, player.refusedOffer
  record.choice 0x8A, player.transferStatus
  record.number 0x8B, int8, player.suitors
  record.number 0xED, int8, player.morale

func exchangeCountry(record: Record; club: var Club) =
  ## Where a team belongs: a club to a country, a country to a continent, whose numbers follow those
  ## of the clubs.
  const firstContinent = 1100
  var number = if club.continent.isSome: firstContinent + ord(club.continent.get)
               elif club.nation.isSome: int(club.nation.get)
               else: -1
  record.number 0x1C, int16, number
  let continent = number - firstContinent
  club.continent = none(Continent)
  club.nation = none(ClubId)
  if continent in 0 .. ord(high(Continent)): club.continent = some(Continent(continent))
  elif number >= 0: club.nation = some(ClubId(number))

func exchangeTeam(record: Record; club: var Club) =
  ## Who plays, and how.
  for i, player in club.squad.mpairs: record.link 0xDA + 2 * i, player
  record.number 0x120, uint8, club.squadSize
  record.number 0x122, uint8, club.squadQuality
  record.number 0x123, uint8, club.borrowed
  record.number 0x124, uint8, club.borrowedThisSeason
  for number, shirt in club.shirts.mpairs:
    let start = 0x125 + 4 * (number - 1)
    record.link start, shirt.wearer
    record.number start + 2, uint8, shirt.place
    record.number start + 3, uint8, shirt.run
  record.number 0x165, uint8, club.currentFormation
  record.number 0x166, uint8, club.currentStyle
  record.number 0x167, uint8, club.captain
  record.flag 0x168, club.isCaptainChosen
  record.number 0x169, int16, club.corners
  record.number 0x16B, int16, club.penalties
  for i, shirt in club.nextPenalties.mpairs: record.number 0x16D + 2 * i, int16, shirt
  record.number 0x175, int16, club.freeKicks
  record.choice 0x177, club.matchPhase
  record.number 0x178, int8, club.lastWish

func exchange*(record: Record; dearest: var FeeRecord; start = 0) =
  ## The dearest transfer, somewhere in a record.
  record.date start, dearest.date
  record.number start + 0x3, int32, dearest.firstName
  record.number start + 0x7, int32, dearest.secondName
  record.link start + 0xB, dearest.otherClub
  record.link start + 0xD, dearest.newClub
  record.amount start + 0xF, dearest.fee
  record.number start + 0x17, uint8, dearest.tribunals
  record.number start + 0x18, uint8, dearest.exchanges

func exchange(record: Record; start: int; accounts: var Accounts) =
  for account, amount in accounts.mpairs: record.amount start + 8 * ord(account), amount

func exchangeShortlist*(record: Record; club: var Club) =
  ## Only whom it may want.
  for i, place in club.shortlist.mpairs:
    record.link 0x179 + 5 * i, place.player
    record.link 0x17B + 5 * i, place.insteadOf
    record.number 0x17D + 5 * i, int8, place.importance

func exchange*(record: Record; dearest: var FeeRecord; start = 0) =
  ## The dearest transfer, somewhere in a record.
  record.date start, dearest.date
  record.number start + 0x3, int32, dearest.firstName
  record.number start + 0x7, int32, dearest.secondName
  record.link start + 0xB, dearest.otherClub
  record.link start + 0xD, dearest.newClub
  record.amount start + 0xF, dearest.fee
  record.number start + 0x17, uint8, dearest.tribunals
  record.number start + 0x18, uint8, dearest.exchanges

func exchange*(record: Record; club: var Club) =
  ## All fields of a team but its names.
  record.exchangeCountry club
  record.number 0x1E, int16, club.region
  record.number 0x20, int16, club.developed
  record.number 0x22, uint8, club.x
  record.number 0x23, uint8, club.y
  record.flag 0x24, club.isInEuropeanUnion
  record.link 0x25, club.manager
  record.number 0x2A, int8, club.matchesToProve
  record.number 0x2C, int16, club.confidence
  record.number 0x2E, int16, club.pastConfidence
  record.colors 0x34, club.homeColors
  record.colors 0x38, club.awayColors
  record.number 0x3C, uint8, club.reputation
  record.number 0x3D, uint8, club.blend
  record.number 0x3E, int8, club.extraReputation
  record.number 0x3F, uint8, club.leagueStandard
  record.number 0x40, uint8, club.formation
  record.number 0x41, uint8, club.style
  record.number 0x43, uint8, club.bidInterval
  record.flag 0x44, club.isReserveTeam
  record.number 0x45, int32, club.capacity
  record.number 0x49, int32, club.seats
  record.number 0x4D, int16, club.following
  record.flag 0x4F, club.isUnder21
  record.link 0x51, club.reserves
  record.number 0x53, int32, club.ticketHolders
  record.amount 0x57, club.cash
  record.amount 0x5F, club.wageLimit
  record.shortLink 0x67, club.division
  record.shortLink 0x68, club.lastDivision
  record.number 0x69, uint8, club.lastPosition
  record.number 0x81, int32, club.europeanPoints
  for i in 0 .. high(Form):
    record.number 0x99 + i, int8, club.homeForm[i]
    record.number 0x9E + i, int8, club.awayForm[i]
  record.number 0xA3, int8, club.recentForm
  record.number 0xD8, int8, club.matchesPlayed
  record.number 0xD9, int8, club.cancelledFriendlies
  record.exchangeTeam club
  record.exchangeShortlist club
  for i, scout in club.scouts.mpairs:
    record.number 0x1C9 + 2 * i, uint8, scout.skill
    record.number 0x1CA + 2 * i, uint8, scout.whim
  record.exchange 0x1D3, club.accounts
  record.exchange 0x223, club.lastMonth
  record.exchange 0x273, club.thisSeason
  record.exchange 0x2C3, club.lastSeason
  for account, amount in club.accounts.mpairs: record.amount 0x1D3 + 8 * ord(account), amount
  record.exchange club.dearestPurchase, 0x434
  record.exchange club.dearestSale, 0x44D
  record.amount 0x596, club.transferRecord
  record.number 0x5B9, uint8, club.whim

func exchangeHuman(record: Record; manager: var Manager) =
  ## Who plays as this manager. A special number says that somebody did.
  const (retired, nobody) = (254, 255)
  var number = if manager.human.isSome: int(manager.human.get)
               elif manager.hasRetired: retired
               else: nobody
  record.number 0x17, uint8, number
  manager.hasRetired = number == retired
  manager.human = if number in [retired, nobody]: none(HumanId) else: some(HumanId(number))

func exchange*(record: Record; manager: var Manager) =
  ## All fields of a manager but the names.
  record.link 0x8, manager.nation
  record.link 0xA, manager.favoriteClub
  record.link 0xC, manager.club
  record.link 0xE, manager.nationalTeam
  record.link 0x10, manager.lastClub
  record.link 0x12, manager.lastNationalTeam
  record.link 0x14, manager.player
  record.number 0x16, uint8, manager.yearsInGame
  record.exchangeHuman manager
  record.number 0x18, uint8, manager.reputation
  record.number 0x19, uint8, manager.whim
  record.number 0x1A, uint8, manager.motivation
  record.number 0x1B, uint8, manager.judgement
  record.number 0x1C, int8, manager.grudges
  record.number 0x1D, uint8, manager.formation
  record.number 0x1E, uint8, manager.style
  record.number 0x1F, int32, manager.points
  record.number 0x23, int32, manager.monthPoints

func exchange*(record: Record; human: var Human) =
  record.link 0x0, human.manager
  record.flag 0x11FA, human.isOnHoliday

func exchange*(record: Record; table: var LeagueTable) =
  ## A table without its lines.
  record.number 0x3, int8, table.matches
  record.number 0x4, int8, table.goUp
  record.number 0x5, int8, table.playToGoUp
  record.number 0x6, int8, table.playToStay
  record.number 0x7, int8, table.goDown

func exchange*(record: Record; line: var Standing) =
  record.link 0x0, line.club
  record.choice 0x2, line.fate
  record.number 0x3, int8, line.played
  record.number 0xE, uint8, line.points

func exchange*(record: Record; transfer: var Transfer) =
  record.date 0x1, transfer.date
  record.link 0x4, transfer.player
  record.link 0x6, transfer.oldClub
  record.link 0x8, transfer.newClub
  record.choice 0xA, transfer.kind
  record.amount 0xB, transfer.fee
  record.flag 0x13, transfer.isByTribunal
  record.number 0x14, uint8, transfer.exchanges

func exchange*(record: Record; criteria: var Criteria) =
  ## What a search is for, in a form of the port's own.
  record.choice 0x1, criteria.usualPlace
  record.choice 0x2, criteria.status
  record.choice 0x3, criteria.position
  record.choice 0x4, criteria.side
  record.choice 0x5, criteria.age
  record.choice 0x6, criteria.value
  record.choice 0x7, criteria.place
  record.flag 0x8, criteria.onlyAvailable
  record.flag 0x9, criteria.onlyFit
  record.choice 0xA, criteria.order
  record.flag 0xB, criteria.hasWords
  for skill, limits in criteria.skills.mpairs:
    record.number 0xC + 2 * ord(skill), uint8, limits[least]
    record.number 0xD + 2 * ord(skill), uint8, limits[most]

func exchange*(record: Record; appearance: var Appearance) =
  ## What the wearer of a shirt did in a match, but for how well he plays now.
  record.link 0x0, appearance.wearer
  record.choice 0xA, appearance.status
  record.number 0xB, uint8, appearance.minuteOn
  record.number 0xC, uint8, appearance.minuteOff
  record.number 0xD, int8, appearance.foulsSinceCard
  record.number 0xE, uint8, appearance.yellowCards
  record.number 0xF, uint8, appearance.redCard
  record.number 0x10, int8, appearance.disciplinePoints
  record.number 0x11, int8, appearance.fouledBy
  for deed, tally in appearance.tallies.mpairs:
    let start = if deed == otherWork: 0x29 else: 0x12 + 2 * ord(deed)
    record.number start, int8, tally.tried
    record.number start + 1, int8, tally.done
  record.number 0x26, uint8, appearance.goals
  record.number 0x27, int8, appearance.assists
  record.number 0x28, int8, appearance.dribbles
  record.number 0x2B, int8, appearance.fitness
  record.number 0x2C, int16, appearance.condition
  record.number 0x2E, int32, appearance.ratingPoints
  record.number 0x32, uint8, appearance.rating

func exchange(record: Record; offset: int; score: var Score) =
  for i, goals in [addr score.halfTime, addr score.fullTime, addr score.extraTime,
                   addr score.shootout]:
    record.number offset + 2 * i, int8, goals[]

func exchange(record: Record; i: int; team: var MatchTeam) =
  ## A side of the match, 0 or 1.
  record.link 0x2 + 2 * i, team.club
  record.number 0x8 + i, int8, team.goals
  record.flag 0xB + i, team.hasGoalkeeper
  for third, strength in team.lineStrengths.mpairs:
    record.number 0xD + 4 * ord(third) + 2 * i, int16, strength
  record.number 0x19 + 2 * i, int16, team.standing
  record.number 0x1D + 2 * i, int16, team.effort
  record.number 0x23 + i, int8, team.importance
  record.number 0x25 + i, int8, team.firstLegGoals
  record.exchange 0x27 + i, team.score
  record.colors 0x2F + 4 * i, team.colors
  record.number 0x37 + i, int8, team.shotsOnTarget
  record.number 0x39 + i, int8, team.shotsOffTarget
  record.number 0x3B + i, int8, team.freeKicks
  record.number 0x3D + i, int8, team.corners
  record.number 0x6A1 + i, int8, team.substitutions
  record.number 0x6A3 + i, int8, team.replacedCount
  record.number 0x6A5 + i, int8, team.sentOffCount
  record.number 0x69F + i, uint8, team.shownCaptain
  for zone in low(Zone) .. high(Zone):
    let start = 0x74F + 150 * i + 2 * zone
    record.number start, int16, team.zonesTried[zone]
    record.number start + 50, int16, team.zonesWon[zone]
    record.number start + 100, int16, team.zonesDefended[zone]
  record.number 0x87B + 4 * i, int32, team.fans

func exchangeIncidents(record: Record; incidents: var seq[Incident]) =
  var count = incidents.len
  record.number 0x747, uint8, count
  incidents.setLen(count)
  for i, incident in incidents.mpairs:
    let start = 0x6A7 + 4 * i
    record.choice start, incident.side
    record.number start + 1, uint8, incident.shirt
    record.number start + 2, uint8, incident.minute
    record.choice start + 3, incident.kind

func exchange*(record: Record; match: var Match) =
  ## The match that is played, but for the clock and the appearances.
  record.shortLink 0x0, match.competition
  record.number 0x1, int8, match.round
  record.link 0x6, match.venue
  record.number 0xA, int8, match.pressure
  record.choice 0x21, match.decision
  record.choice 0x22, match.showing
  for side, team in match.teams.mpairs: record.exchange ord(side), team
  record.exchangeIncidents match.incidents
  record.number 0x748, int8, match.bestShirt
  record.link 0x74D, match.bestTeam
  record.number 0x883, int32, match.attendance
