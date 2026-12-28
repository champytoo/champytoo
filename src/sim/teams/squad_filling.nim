## Teams with too few players get some that are made up, so that every match can be played.

import std/options
import ../[games, teams]
import ../players/[new_names, new_players]
import formations, suitability

type
  Filling* = object
    ## The work on one team. The changes are also made in the game that it is done with.
    club*: ClubId
    models: seq[PlayerId] ## for new ones, as far as they are not used
    choice: Option[NameChoice] ## once somebody new is needed, as it takes long to find
    spareIds*: seq[PlayerId] ## numbers that no player has, for new ones
    newPlayers*: seq[NewPlayer]
    attempts*: int ## to make up a player; it fails if nobody is a model for him
  Surroundings* = object
    ## What does not change meanwhile.
    names*: seq[KnownName]
    spell*: Spelling
    homes*: seq[Home]
    playerCount*: int ## how many there are who are not made up
  Need = object
    ## Who is looked for.
    place: Place
    skill: int ## that he needs at the place, if he is in the squad already
    isYoung, isHealthy: bool

const
  wantedPlaces: array[11, Place] = [0, 10, 6, 8, 8, 20, 16, 18, 18, 28, 28]
    ## A team, again and again until there are enough.
  squadSize = 22
  nationalSquadSize = 25
  mostEver: array[bool, int] = [mostSquadPlayers, fullSquad] ## by whether the game is being set up
  fewestKeepers = 2
  fewestOthers = 16 ## who can play today
  (ownSkill, someSkill) = (160, 120)
  modelsToKeep = 50 ## however unlike the team they are
  (lowestStanding, highestStanding) = (30, 170)
  usualStanding = 60 ## no team counts as worse
  tooWeak = 50
  tooGoodForCountry = 35

func addToSquad(game: var Game; id: ClubId; player: PlayerId) =
  ## Let somebody belong to a team, if it has a place and he does not yet.
  if id in game.standIns: return
  template club: untyped = game.clubs[id]
  if some(player) in club.squad.toOpenArray(0, club.squadSize - 1): return
  if club.squadSize >= mostEver[game.isBeingSetUp]: return
  club.squad[club.squadSize] = some(player)
  inc club.squadSize

func addBorrowed(game: var Game; id: ClubId; playerCount: int) =
  ## Let those who are on loan belong to the team.
  if game.clubs[id].borrowed == 0 or game.isNational(id): return
  for number in 0 ..< playerCount:
    let player = PlayerId(number)
    if game.players[player].isOnLoan and game.players[player].loanClub == some(id):
      game.addToSquad(id, player)

func listModels(game: var Game; id: ClubId; playerCount: int): seq[PlayerId] =
  ## The players who can be a model for one of this team. Those who are too good or too weak get a
  ## mark.
  let standing = max(usualStanding, game.clubs[id].standing(lowestStanding, highestStanding))
  let best = standing + (if game.isNational(id): tooGoodForCountry else: 0)
  var left = playerCount - modelsToKeep
  result = @[]
  for number in 0 ..< playerCount:
    template player: untyped = game.players[PlayerId(number)]
    player.isMarked = left > 0 and player.usualLevel notin standing - tooWeak .. best
    if player.isMarked: dec left else: result.add PlayerId(number)

func isBetter(player, other: Player; need: Need): bool =
  ## Is he the better model? For a young player that is the weaker one.
  if need.isYoung: player.usualLevel < other.usualLevel
  else: player.usualLevel > other.usualLevel

func findModel(game: Game; models: seq[PlayerId]; need: Need; nation: ClubId;
               homes: seq[Home]): Option[PlayerId] =
  ## The best model for a new player, from as near to his country as there is one.
  var nearest: array[Kinship, Option[PlayerId]]
  for id in models:
    template player: untyped = game.players[id]
    if need.isYoung and player.daysInjured != 0: continue
    if player.rateSkill(need.place) < ownSkill: continue
    let kinship = max(sameRegion, homes.findKinship(player.nation.get, nation))
    let best = nearest[kinship]
    if best.isNone or player.isBetter(game.players[best.get], need): nearest[kinship] = some(id)
  for best in nearest:
    if best.isSome: return best
  none(PlayerId)

func chooseNames(game: Game; surroundings: Surroundings; id: ClubId): NameChoice =
  ## What new players of a team can be called.
  let home = if game.clubs[id].isUnder21: game.clubs[id].nation.get else: game.homeOf(id)
  template list(kind: NameKind): seq[int] =
    var random = beginNames(int(id), kind, game.clubs[home].personality)
    listNames(surroundings.names, surroundings.homes, home, kind, random)
  NameChoice(first: list(firstName), family: list(familyName))

func addNewPlayer(game: var Game; filling: var Filling; need: Need; surroundings: Surroundings) =
  ## Make up a player and add him to the team.
  let model = game.findModel(filling.models, need, game.homeOf(filling.club), surroundings.homes)
  inc filling.attempts
  if model.isNone: return
  let id = filling.spareIds[filling.newPlayers.len]
  if filling.choice.isNone: filling.choice = some(game.chooseNames(surroundings, filling.club))
  let newPlayer = game.makeUp(id, model.get, filling.club, need.isYoung, filling.choice.get,
                              surroundings.names, surroundings.spell)
  filling.newPlayers.add newPlayer
  var player = game.players[model.get]
  newPlayer.change(player)
  game.players[id] = player
  game.players[model.get].isMarked = true
  filling.models.delete(filling.models.find(model.get))
  game.addToSquad(filling.club, id)

func findMember(game: Game; id: ClubId; need: Need; isTaken: openArray[bool]): Option[int] =
  ## The first in the squad who can do it and does nothing else, by his place there.
  template club: untyped = game.clubs[id]
  for i in 0 ..< club.squadSize:
    template player: untyped = game.players[club.squad[i].get]
    if isTaken[i] or need.isHealthy and player.daysInjured != 0: continue
    if player.rateSkill(need.place) >= need.skill: return some(i)
  none(int)

func findOrMakeUp(game: var Game; filling: var Filling; need: Need; isTaken: var openArray[bool];
                  surroundings: Surroundings): bool =
  ## Give somebody the task, a new player if nobody in the squad can do it. Was there nobody?
  let member = game.findMember(filling.club, need, isTaken)
  if member.isNone: game.addNewPlayer(filling, need, surroundings)
  isTaken[member.get(game.clubs[filling.club].squadSize - 1)] = true
  member.isNone

func fillSquad*(game: var Game; filling: var Filling; surroundings: Surroundings) =
  ## Give a team enough players for a squad, unless it is in a division that is played.
  let id = filling.club
  game.addBorrowed(id, surroundings.playerCount)
  filling.models = game.listModels(id, surroundings.playerCount)
  if game.isPlayed(id): return
  let enough = if game.isNational(id): nationalSquadSize else: squadSize
  var isTaken: array[mostSquadPlayers, bool]
  var i = 0
  while game.clubs[id].squadSize < enough:
    let need = Need(place: wantedPlaces[i mod wantedPlaces.len], skill: ownSkill,
                    isYoung: game.clubs[id].isUnder21)
    discard game.findOrMakeUp(filling, need, isTaken, surroundings)
    inc i

func fillTeam*(game: var Game; filling: var Filling; canPlay: proc (id: PlayerId): bool;
               surroundings: Surroundings) {.effectsOf: canPlay.} =
  ## Give a club enough young players for today's match, if too many cannot play in it.
  let id = filling.club
  if game.isNational(id): return
  var count: array[bool, int] # of the goalkeepers and the others who can play
  for i in 0 ..< game.clubs[id].squadSize:
    let member = game.clubs[id].squad[i].get
    if canPlay(member): inc count[game.players[member].positions[goalkeeper] == 0]
  var isTaken: array[mostSquadPlayers, bool]
  var i = 0
  while (count[false] < fewestKeepers or count[true] < fewestOthers) and
      game.clubs[id].squadSize < fullSquad:
    let place = wantedPlaces[i mod wantedPlaces.len]
    let need = Need(place: place, skill: someSkill, isYoung: true, isHealthy: true)
    if game.findOrMakeUp(filling, need, isTaken, surroundings): inc count[place != goalPlace]
    inc i
