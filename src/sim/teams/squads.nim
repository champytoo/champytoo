## The players of a team: how to compare them, who wears which shirt, and how squads change.

import std/algorithm
import ../[games, lists, teams]
import formations, lineups

# --- Squads ---
# The players of a team: how to compare them, and who wears which shirt.
#
# Players without a shirt do not take part in the next match.

type
  SquadTopic* = enum
    ## What a list of the players can tell of each.
    playingPositions, physicalCondition, moraleLevel, playerForm, averageRatings, goalsScored,
    goalAssists, manOfMatchAwards, disciplinaryPoints, contractEnd, weeklyWage, estimatedValue
  SquadMember* = object
    ## A player as one of a team.
    id*: PlayerId
    player*: Player ## his season is what he did for this team
    value*: float ## in pounds; only known where a list is about it
    measure*: float ## what the list tells of him: the greatest number comes first

const
  mostBest = 3
  farOff = 3000 ## days: later than any contract ends
  mostCondition = 10000
  highestLevel* = 5 ## of morale and form; the lowest is 0
  moralePerLevel = 4
  noDate = Date(year: 1900) ## when a contract ends that nobody has written down

iterator squadPlayers*(club: Club): PlayerId =
  ## Everybody in the squad, in the order last shown.
  for i in 0 ..< club.squadSize: yield club.squad[i].get

func isInSquad*(club: Club; id: PlayerId): bool =
  for player in club.squadPlayers:
    if player == id: return true
  false

func isLentOut*(game: Game; team: ClubId; player: Player): bool =
  ## Does a player of this club play for another one now?
  not game.isNational(team) and player.isOnLoan and player.loanClub != some(team)

func isBorrowed*(game: Game; team: ClubId; player: Player): bool =
  ## Does the club have the player only for a while?
  not game.isNational(team) and player.isOnLoan and player.loanClub == some(team)

func formLevel*(player: Player): int =
  ## From 0 to 5, for his last matches.
  clamp(player.form * 3 div 10 - 17, 0, highestLevel)

func moraleLevel*(player: Player): int = player.morale div moralePerLevel

func physicalCondition*(player: Player): int =
  ## In percent.
  player.condition * player.fitness div mostCondition

func averageRating(record: PlayingRecord): int =
  ## In hundredths, or 0 without a game.
  if record.games == 0: 0 else: record.ratingSum * 100 div record.games

func measureFor*(member: SquadMember; topic: SquadTopic; isNational: bool; today: Date): float =
  ## The number by which a list about a topic compares a player. For a national team it counts what
  ## he did for his country.
  template player: untyped = member.player
  template record: untyped = (if isNational: player.nationalSeason else: player.season)
  case topic
  of playingPositions: float(player.rankPositions)
  of physicalCondition:
    if player.daysInjured != 0: 0.0
    else: float(player.physicalCondition)
  of moraleLevel: float(moraleLevel(player))
  of playerForm: float(formLevel(player))
  of averageRatings: float(record.averageRating)
  of goalsScored: float(record.goals)
  of goalAssists: float(record.assists)
  of manOfMatchAwards: float(record.bestMan)
  of disciplinaryPoints: (if isNational: 0.0 else: float(player.season.discipline))
  of contractEnd: float(max(0, farOff - today.daysUntil(player.contractEnds.get(noDate))))
  of weeklyWage: (if player.isContractOver: 0.0 else: player.wage)
  of estimatedValue: member.value

func sortMembers*(members: var seq[SquadMember]) =
  ## Put those with the greatest numbers first.
  members.sortBySwapping(func (one, other: SquadMember): bool = one.measure > other.measure)

func findBest*(members: seq[SquadMember]): seq[PlayerId] =
  ## The players with the highest reputation, up to three.
  result = @[]
  for _ in 1 .. mostBest:
    var next = none(int)
    for i, member in members:
      if not member.player.isMadeUp and member.id notin result:
        if next.isNone or members[next.get].player.reputation < member.player.reputation:
          next = some(i)
    if next.isSome: result.add members[next.get].id

func findShirt*(club: Club; player: PlayerId): Option[int] =
  ## The number that a player wears.
  for number, shirt in club.shirts:
    if shirt.wearer == some(player): return some(int(number))
  none(int)

func findFreeShirt*(club: Club; first = 1): Option[int] =
  ## The lowest number that nobody wears, from the first one on that will do.
  for number, shirt in club.shirts:
    if number >= first and shirt.wearer.isNone: return some(int(number))
  none(int)

func hasPlayer*(club: Club; player: PlayerId): bool =
  for other in club.squadPlayers:
    if other == player: return true
  false

func swapDuties(club: var Club; number, other: int) =
  ## Let the captain and those who take set pieces stay the same persons when two change numbers.
  func change(wearer: var int) =
    if wearer == number: wearer = other
    elif wearer == other: wearer = number
  change(club.captain)
  change(club.corners)
  change(club.freeKicks)
  change(club.penalties)

func giveShirt*(club: var Club; number: int; player: PlayerId) =
  ## Let the player wear a number. Whoever has it gets the one that the player had, if any.
  let wearer = club.shirts[number].wearer
  let before = club.findShirt(player)
  if before.isSome:
    club.shirts[before.get].wearer = none(PlayerId)
    if wearer.isSome and club.hasPlayer(wearer.get):
      club.shirts[before.get].wearer = wearer
      if number <= lineupSize and before.get <= lineupSize: club.swapDuties(number, before.get)
  club.shirts[number].wearer = some(player)

func dropFromSquad(club: var Club; player: PlayerId) =
  ## Let somebody no longer belong to the squad. Its last one takes his place.
  for i in 0 ..< club.squadSize:
    if club.squad[i] == some(player):
      club.squad[i] = club.squad[club.squadSize - 1]
      dec club.squadSize
      return

func sendGuestsAway*(game: var Game; team: ClubId; playerCount: int): seq[PlayerId] =
  ## Take back what a team got to be full for a while: players who were made up, who are returned,
  ## and those who are only on loan. Everybody from `playerCount` on is made up.
  template club: untyped = game.clubs[team]
  var i = 0
  result = @[]
  while i < club.squadSize:
    let member = club.squad[i].get
    if int(member) < playerCount: inc i
    else:
      let shirt = club.findShirt(member)
      if shirt.isSome: club.shirts[shirt.get].wearer = none(PlayerId)
      club.dropFromSquad(member) # so that somebody else is at this place now
      result.add member
  if club.borrowed == 0: return
  var borrowed: seq[PlayerId]
  for member in club.squadPlayers:
    if game.isBorrowed(team, game.players[member]): borrowed.add member
  for member in borrowed.sortedByIt(int(it)): club.dropFromSquad(member)

# --- Squad changes ---
# What becomes of the squad of a club when a player comes or goes.

func takeOffShirt*(club: var Club; player: PlayerId) =
  ## A player is not in the team for the next match any more.
  for shirt in club.shirts.mitems:
    if shirt.wearer == some(player):
      shirt.wearer = none(PlayerId)
      return

func findInSquad(club: Club; player: PlayerId): Option[int] =
  for i in 0 ..< club.squadSize:
    if club.squad[i] == some(player): return some(i)
  none(int)

func leaveSquad*(club: var Club; player: PlayerId) =
  ## The last one of the squad takes the place of a player who leaves.
  let place = club.findInSquad(player)
  if place.isNone: return
  club.squad[place.get] = club.squad[club.squadSize - 1]
  dec club.squadSize

func withdraw*(club: var Club; player: PlayerId; takesShirt: bool) =
  ## Take somebody out of his national team, which needs another one then.
  if takesShirt:
    club.takeOffShirt(player)
    club.leaveSquad(player)
  inc club.missing

func enterSquad*(game: var Game; id: ClubId; player: PlayerId) =
  ## Clubs that are no real ones have no squad, and for a full one the player is forgotten.
  if id in game.standIns or game.clubs[id].findInSquad(player).isSome: return
  let most = if game.isBeingSetUp: fullSquad else: mostSquadPlayers
  if game.clubs[id].squadSize >= most: return
  game.clubs[id].squad[game.clubs[id].squadSize] = some(player)
  inc game.clubs[id].squadSize

func rateSquad*(game: var Game; id: ClubId) =
  ## Work out how good a squad is: from the reputation of its best sixteen, who come first then, and
  ## from that of the club for as many as it does not have.
  const (counted, base, best) = (16, 26, 255)
  if id in game.standIns or game.clubs[id].continent == some(defunct): return
  template club: untyped = game.clubs[id]
  var ranking: seq[tuple[player: PlayerId; reputation: int]]
  for i in 0 ..< club.squadSize:
    let player = club.squad[i].get
    ranking.add (player, game.players[player].reputation)
  ranking.sortBySwapping(proc (one, other: tuple[player: PlayerId; reputation: int]): bool =
    one.reputation > other.reputation)
  for i, place in ranking: club.squad[i] = some(place.player)
  let count = min(ranking.len, counted)
  var sum = (counted - count) * 10 * club.reputation
  for (_, reputation) in ranking[0 ..< count]: sum += reputation + reputation * 3 div 7 - base
  club.squadQuality = clamp(if count == 0: 10 * club.reputation else: sum div counted, 0, best)
