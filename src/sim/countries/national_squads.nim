## Whom the manager of a country calls up, if the computer is the manager, and who comes instead of
## those who have withdrawn.

import std/options
import ../[bugs, games, random, teams]
import ../competitions/competition_ranks
import ../players/[bans, morale]
import ../teams/[formations, squad_changes, suitability]

type
  Matches* = object
    ## What a squad is for.
    team*: ClubId ## the first team of a country, or that of its players under 21
    country*: ClubId
    count*: int
    days*: int ## how long they take, about
  IsBusy* = proc (club: ClubId): bool
    ## Does a club need its players for a match of its own?
  Replacements* = object
    players*: seq[PlayerId]
    tookYoungster*: bool ## at least one comes from the team below
  Wanted = object
    ## Who is looked for.
    place: int ## below 0 for any but the goal
    isReplacement: bool

const
  mostNamed* = 25
  anyPlace = -2
  noPlace = -1 ## where nobody knows for what somebody was called up
  squadPlaces = [0, 0, 0, 10, 10, 6, 6, 8, 8, 8, 8, 20, 16, 18, 18, 18, 28, 28, 20, 28, 18, 28,
                 anyPlace, anyPlace, anyPlace]
  pointsAnywhere = 200
  oldestUnder21 = 21
  grownUp = 20 ## the younger ones are not trusted yet
  quiteSettled = 50
  divisionCost = 25
  usualPleasure* = 10

func isUnder21(matches: Matches): bool = matches.team != matches.country

func judge(game: Game; player: Player; place: int; isUnder21: bool): int =
  ## How well he would do for his country. For the first team, the young, those who seldom play for
  ## their club and those from lower divisions count less.
  let points = if place < 0: pointsAnywhere else: player.rateSkill(place)
  let level = addForm(player.reputation, player.nationalForm) + player.morale - usualMorale
  if points == 0: return 0
  result = if points < 0: points + level else: points * level div pointsAnywhere
  if isUnder21: return
  let age = player.age(game.today.get)
  if age < grownUp: result = result * (age - 10) div 10
  if player.settled < quiteSettled: result = result * max(0, player.settled) div quiteSettled
  if player.club.isSome: result -= divisionCost * game.findTier(player.club.get)

func isFree(game: Game; player: Player; matches: Matches): bool =
  ## Can he play in most of the matches, and in this team?
  let ban = player.bans[internationalBan]
  let today = game.today.get
  player.nation == some(matches.country) and player.daysInjured <= matches.days div 3 and
    not (ban.state(today) == bannedNow and ban.matches >= matches.count) and
    (not matches.isUnder21 or player.age(today) <= oldestUnder21)

func suits(player: Player; wanted: Wanted): bool =
  ## Is he a goalkeeper if one is wanted, and none otherwise? If a goalkeeper has withdrawn, anybody
  ## is better than nobody.
  let isKeeper = player.positions[goalkeeper] > 0
  if wanted.place == goalPlace: isKeeper or wanted.isReplacement else: not isKeeper

func canCome(player: Player; matches: Matches; wanted: Wanted): bool =
  ## The first team may take players from the one below, if it needs them later.
  player.callUp == notCalledUp or
    wanted.isReplacement and not matches.isUnder21 and player.callUp == inUnder21Team

func findBest(game: Game; matches: Matches; members: openArray[PlayerId]; wanted: Wanted;
              isBusy: IsBusy): Option[PlayerId] {.effectsOf: isBusy.} =
  ## The best of the players of a country who can come.
  var best = low(int)
  result = none(PlayerId)
  for id in members:
    template player: untyped = game.players[id]
    if not player.canCome(matches, wanted) or not player.suits(wanted) or
        not game.isFree(player, matches): continue
    let judgement = game.judge(player, wanted.place, matches.isUnder21)
    if judgement > best and not (matches.isUnder21 and not wanted.isReplacement and
                                 player.club.isSome and isBusy(player.club.get)):
      result = some(id)
      best = judgement

func findYoungTeam*(game: Game; country: ClubId): Option[ClubId] =
  ## The team of the players under 21.
  for id, club in game.clubs:
    if club.isUnder21 and club.nation == some(country): return some(id)
  none(ClubId)

func please*(game: var Game; id: PlayerId; pleasure: int; random: var Random) =
  ## Somebody is glad to be called up.
  template player: untyped = game.players[id]
  let motivation = if player.club.isSome: game.motivationFor(player.club.get) else: none(int)
  player.changeMorale(pleasure, player.age(game.today.get), motivation, random)

func invite(game: var Game; matches: Matches; id: PlayerId; place, pleasure: int;
            random: var Random) =
  ## Call somebody up for a place.
  game.enterSquad(matches.team, id)
  template player: untyped = game.players[id]
  player.callUp = if matches.isUnder21: inUnder21Team else: inNationalTeam
  player.calledFor = place
  game.please(id, pleasure, random)

func sendHome*(game: var Game; country: ClubId; members: openArray[PlayerId]) =
  ## The matches are over. A person who leads a country sends the first team home by themselves.
  let isLedByHuman = game.isLedByHuman(country)
  for id in members:
    template player: untyped = game.players[id]
    if not isLedByHuman or player.callUp in {sentHomeInjured, inUnder21Team}:
      player.callUp = notCalledUp

func callUp*(game: var Game; matches: Matches; members: openArray[PlayerId]; isBusy: IsBusy;
             random: var Random): seq[PlayerId] {.effectsOf: isBusy.} =
  ## Name a new squad. `members` are all players of the country.
  game.clubs[matches.team].squadSize = 0
  result = @[]
  for place in squadPlaces:
    let best = game.findBest(matches, members, Wanted(place: place), isBusy)
    if best.isNone: continue
    let pleasure = random.below(6) + (if matches.isUnder21: 0 else: 5)
    game.invite(matches, best.get, place, pleasure, random)
    result.add best.get

func releaseOne(game: var Game; members: openArray[PlayerId]): int =
  ## Forget one of those who have withdrawn. Returns the place that is free now.
  for id in members:
    template player: untyped = game.players[id]
    if player.callUp == sentHomeInjured:
      player.callUp = notCalledUp
      return player.calledFor
  noPlace

func replaceMissing*(game: var Game; matches: Matches; members: openArray[PlayerId];
                     youngTeam: Option[ClubId]; kept: set[Bug];
                     random: var Random): Replacements =
  ## Call up somebody for each player who has withdrawn. If one of them comes from the team below,
  ## that team misses one for him. With `extraYoungsters` it also misses one for each who comes
  ## after him, wherever they come from.
  result = Replacements()
  while game.clubs[matches.team].missing != 0:
    let place = game.releaseOne(members)
    let best = game.findBest(matches, members, Wanted(place: place, isReplacement: true),
                             proc (club: ClubId): bool = false)
    if best.isSome:
      let isYoungster = game.players[best.get].callUp == inUnder21Team
      if isYoungster: result.tookYoungster = true
      if youngTeam.isSome and
          (isYoungster or result.tookYoungster and extraYoungsters in kept):
        inc game.clubs[youngTeam.get].missing
      game.invite(matches, best.get, place, usualPleasure, random)
      result.players.add best.get
    dec game.clubs[matches.team].missing
