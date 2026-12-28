## Who becomes a manager when one has retired. Mostly it is somebody whom nobody knows, but it can
## be a player who is old enough to stop.

import ../[games, random]
import ../players/careers

const
  mostSkill = 200
  mostFame = 100 ## of somebody unknown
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
  manager.motivation = random.below(mostSkill) + 1
  manager.judgement = random.below(mostSkill) + 1
  manager.reputation = random.below(mostFame) + 1
  manager.grudges = 0
  manager.points = 0

func isOldEnough(game: Game; player: Player): bool =
  const (oldAge, keeperYears) = (32, 2)
  let isKeeper = player.positions[goalkeeper] > 0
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
