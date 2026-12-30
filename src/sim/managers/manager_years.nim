## How managers change from year to year and retire, and who comes after them. People who play begin
## and stop too.

import std/options
import ../[games, random, teams]
import ../players/careers
import ../teams/team_search

# --- Manager years ---
# What a year does to a manager: his name follows what he has reached, and in the end he retires.

const
  pointsPerFame = 1000
  (leastFame, mostFame) = (1, 200)

func isUnseen*(game: Game; manager: Manager): bool =
  ## Is he at a club whose league was not played this season? Then he could hardly earn any points.
  manager.club.isSome and game.clubs[manager.club.get].newest.season != game.season

func updateReputation*(manager: var Manager; isUnseen: bool) =
  ## A manager becomes known faster than he is forgotten. Nobody is forgotten who was not seen.
  let earned = manager.points div pointsPerFame
  if earned > manager.reputation:
    manager.reputation = min((earned + 2 * manager.reputation) div 3, mostFame)
  elif not isUnseen: manager.reputation = max((5 * manager.reputation + earned) div 6, leastFame)

func decidesToRetire*(manager: Manager; seasonsBegun: int; random: var Random): bool =
  ## Is it enough after all these years? The best go on for longer, and so does who has a job at a
  ## club. Nobody retires who leads a country or plays himself, and few after the first season.
  const
    (leastYears, anyYears) = (7, 8)
    famePerYear = 30
    yearsForJob = 10
    firstSeasonOdds = 4
  let years = leastYears + manager.reputation div famePerYear +
    (if manager.club.isSome: yearsForJob else: 0)
  manager.yearsInGame >= random.below(anyYears) + years and
    manager.human.isNone and not manager.hasRetired and manager.nationalTeam.isNone and
    (seasonsBegun > 1 or random.isOneIn(firstSeasonOdds))

# --- Successors ---
# Who becomes a manager when one has retired. Mostly it is somebody whom nobody knows, but it can
# be a player who is old enough to stop.

const
  bestManager = 200
  mostUnknownFame = 100 ## of somebody unknown
  leader = 10 ## how much influence somebody has who is likely to become a manager
  attachment = 5000 ## from where on a former club is the favorite one

func begin*(game: var Game; id: ManagerId; random: var Random) =
  ## Put somebody unknown in the place of a manager. The former clubs stay, as in the original.
  template manager: untyped = game.managers[id]
  manager.favoriteClub = none(ClubId)
  manager.club = none(ClubId)
  manager.nationalTeam = none(ClubId)
  manager.yearsInGame = 0
  if manager.player.isSome: game.players[manager.player.get].manager = none(ManagerId)
  manager.player = none(PlayerId)
  manager.human = none(HumanId)
  manager.hasRetired = false
  manager.motivation = random.below(bestManager) + 1
  manager.judgement = random.below(bestManager) + 1
  manager.reputation = random.below(mostUnknownFame) + 1
  manager.grudges = 0
  manager.points = 0

func isOldEnough(game: Game; player: Player): bool =
  const (oldAge, keeperYears) = (32, 2)
  let isKeeper = player.canKeepGoal
  player.age(game.today.get) >= oldAge + (if isKeeper: keeperYears else: 0)

func comesForward(game: Game; player: Player; random: var Random): bool =
  ## Would a player like to be a manager? Each thinks of it once in five years.
  const everyYears = 5
  if not game.isOldEnough(player) or (game.seasonsBegun + player.aging) mod everyYears != 0:
    return false
  let isLeader = player.attributes[influence] >= leader and
    player.potential >= random.below(100) + 50
  isLeader or not random.isOneIn(2)

func findFormerPlayer*(game: Game; nation: ClubId; playerCount: int;
                       random: var Random): Option[PlayerId] =
  ## One of the old players of a country who would like to be a manager, if there is any. The more
  ## influence somebody has on others, the better his chances.
  result = none(PlayerId)
  for number in 0 ..< playerCount:
    let id = PlayerId(number)
    template influenceOf(player: PlayerId): int = game.players[player].attributes[influence]
    if game.players[id].nation != some(nation) or game.players[id].manager.isSome: continue
    if not game.comesForward(game.players[id], random): continue
    if result.isSome:
      let own = id.influenceOf + random.below(10)
      if own <= random.below(10) + result.get.influenceOf: continue
    result = some(id)

func findFavoriteClub(game: Game; career: Career): Option[ClubId] =
  ## Where somebody played most, if the club is well known or he was there for long.
  var games: seq[int]
  games.setLen(game.clubs.len)
  for season in career:
    if season.club.isSome: games[int(season.club.get)] += season.record.games
  var most = attachment - 1
  result = none(ClubId)
  for id, club in game.clubs:
    let attached = games[int(id)] * club.reputation * club.reputation
    if attached > most:
      most = attached
      result = some(id)

func takeOver*(game: var Game; id: ManagerId; player: PlayerId; career: Career; skilled: Player;
               random: var Random) =
  ## Let a player become a manager. His skills are those of `skilled`, which is himself.
  const luck = 120
  template manager: untyped = game.managers[id]
  template former: untyped = game.players[player]
  let favorite = game.findFavoriteClub(career)
  if favorite.isSome: manager.favoriteClub = favorite
  manager.player = some(player)
  game.players[player].manager = some(id)
  let talent = skilled.potential div 5
  manager.judgement = talent + random.below(luck) + 1 + 2 * skilled.attributes[adaptability]
  manager.motivation = talent + random.below(luck) + 1 + 2 * skilled.attributes[influence]
  let experience = former.caps + random.swing(20)
  manager.reputation = former.potential * 10 div (20 - clamp(experience, 0, 50) div 5)

# --- People who play ---
# How somebody begins to play as a manager: which teams they can lead, and what kind of manager they
# are at first. And how they stop.

const
  mostHumans* = 16 ## people who play the same game, in the original
  startReputation = 85

func requestVacantTeam*(game: Game; number: int; mostHumans = int.high): TeamRequest =
  ## The teams for the person with this number. In the original one too many could look for a team,
  ## but got none.
  result.kind = vacantTeams
  if game.humans.len < mostHumans: result.newManager = some(number)

func mayLead*(game: Game; team: ClubId; firstName, secondName: string): bool =
  ## Can somebody with this name begin at a team? At a national team only its own manager can.
  if not game.isNational(team): return true
  let manager = game.clubs[team].manager
  manager.isSome and game.managers[manager.get].firstName == firstName and
    game.managers[manager.get].secondName == secondName

func newManager*(game: Game; team: ClubId; firstName, secondName: string): Manager =
  ## The next person to play, from the country of the team. They are not at the team yet.
  Manager(firstName: firstName, secondName: secondName,
          nation: if game.isNational(team): some(team) else: game.clubs[team].nation,
          human: some(HumanId(game.humans.len)), reputation: startReputation)

func retire*(game: var Game; manager: ManagerId) =
  ## Forget the person who plays as this manager. The last person gets the free number, so that the
  ## numbers stay without a gap.
  let (free, last) = (game.managers[manager].human.get, HumanId(game.humans.len - 1))
  game.humans[free] = game.humans[last]
  for other in game.managers.items.mitems:
    if other.human == some(last): other.human = some(free)
  game.managers[manager].human = none(HumanId)
  game.managers[manager].hasRetired = true
  game.humans.items.setLen(int(last))
