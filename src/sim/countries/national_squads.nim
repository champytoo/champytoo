## The squads of countries: when they gather, and whom their managers call up.

import std/options
import ../[bugs, football_year, games, random, teams]
import ../competitions/[competition_ranks, fixtures]
import ../players/[bans, morale]
import ../teams/[formations, squads, suitability]

# --- Gatherings ---
# When a country has to name its squad, and for which matches. Those that follow each other closely
# are for the same squad.

type
  SquadTask* = enum
    ## What there is to do about a national squad today.
    leaveSquad ## the players are together, or it is too late to call up others
    replaceMissing ## others can still come for those who have withdrawn
    nameSquad
    waitForMatches ## they are too far away
    noMatches
  Gathering* = object
    task*: SquadTask
    fixtures*: seq[Fixture] ## the next match, and those that the same squad plays after it
    leastSquad*: int ## how many players have to be named
    days*: int ## about how many until the last of these matches

  Under21Match = object
    ## The next one of the players under 21 of a country.
    isDue*: bool ## it is time to call them up
    date*: Date ## or the last day on which somebody looked for it

const
  mostBetween = 10 ## days between two matches for the same squad, and before the first one
  (firstToReplace, lastToReplace) = (3, 9) ## days before the match
  usualSquad = 18
  daysBeforeUnder21 = 1 .. 28
  firstDayOfSeason = (month: 7, day: 16) ## on which all of them are called up
  busyDays = 2
  seasonStart = (month: 8, day: 1) ## later matches are for another squad

func add(gathering: var Gathering; fixture: Fixture; days: int; game: Game) =
  gathering.fixtures.add fixture
  gathering.leastSquad = max(gathering.leastSquad,
                             game.competitions[fixture.competition].leastSquad)
  gathering.days += days

func chooseTask(daysToMatch: int; previous: FixtureFound): SquadTask =
  ## `previous` is the last match that was played, if any.
  let isTogether = previous.fixture.isSome and previous.days <= mostBetween
  if isTogether: leaveSquad
  elif daysToMatch == mostBetween: nameSquad
  elif daysToMatch in firstToReplace .. lastToReplace: replaceMissing
  else: leaveSquad

func findGathering*(game: Game; team: ClubId; fixturesOn: FixturesOn): Gathering =
  ## The next matches of a national team.
  let search = FixtureSearch(club: some(team))
  # A routine would copy the game.
  template find(start: Date; direction: SearchDirection): FixtureFound =
    search.findNext(start, direction, some(mostDaysAhead), game, fixturesOn)
  let today = game.today.get
  result = Gathering(task: noMatches, leastSquad: usualSquad)
  let next = find(today, forward)
  if next.fixture.isNone: return
  result.add next.fixture.get, next.days, game
  if next.days > mostBetween:
    result.task = waitForMatches
    return
  result.task = chooseTask(next.days, find(today, backward))
  var last = next
  while true:
    let start = last.date.dayAfter
    if (start.month, start.day) == seasonStart: return
    last = find(start, forward)
    if last.fixture.isNone or last.days >= mostBetween: return
    result.add last.fixture.get, last.days + 2, game

func findUnder21Match*(game: Game; team: ClubId; fixturesOn: FixturesOn): Under21Match =
  let search = FixtureSearch(club: some(team), competition: some(game.famous[under21Matches]))
  let today = game.today.get
  let found = search.findNext(today, forward, some(mostDaysAhead), game, fixturesOn)
  Under21Match(date: found.date,
               isDue: (today.month, today.day) == firstDayOfSeason or
                      found.fixture.isSome and found.days in daysBeforeUnder21)

func findClubMatch*(game: Game; club: ClubId; date: Date; fixturesOn: FixturesOn): FixtureFound =
  ## The next match of a club from a day on for which it needs its players.
  FixtureSearch(club: some(club), withNationalTeam: some(false), isFriendly: some(false)).findNext(
    date, forward, some(mostDaysAhead), game, fixturesOn)

func isSoon*(match: FixtureFound): bool = match.fixture.isSome and match.days <= busyDays

# --- National squads ---
# Whom the manager of a country calls up, if the computer is the manager, and who comes instead of
# those who have withdrawn.

type
  Matches* = object
    ## What a squad is for.
    team*: ClubId ## the first team of a country, or that of its players under 21
    country*: ClubId
    count*: int
    days*: int ## how long they take, about
  IsBusy = proc (club: ClubId): bool
    ## Does a club need its players for a match of its own?
  Replacements = object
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

# --- Call ups ---
# How a person who leads a country calls up a player, or lets him go again.

type CallUpAnswer* = enum
  ## What the association says about one more player.
  canCallUp, squadIsFull, isTooLate

func mostPlayers*(task: SquadTask): int =
  ## While there is no match to name the squad for, it is as large as that of a club.
  if task == noMatches: fullSquad else: mostNamed

func answerCallUp*(club: Club; task: SquadTask): CallUpAnswer =
  ## May a person call up somebody for this national team? Once a squad is named, only for those who
  ## have withdrawn.
  let isOpen = case task
    of SquadTask.leaveSquad: false
    of SquadTask.replaceMissing: club.missing > 0
    of nameSquad, waitForMatches, noMatches: true
  if not isOpen: isTooLate
  elif club.squadSize >= task.mostPlayers: squadIsFull
  else: canCallUp

func callUpByHand*(game: var Game; id: PlayerId; task: SquadTask; youngTeam: Option[ClubId];
                   random: var Random) =
  ## The squad of the players under 21 loses him, if he was there.
  template player: untyped = game.players[id]
  let team = player.nation.get
  game.enterSquad(team, id)
  if player.callUp == inUnder21Team and youngTeam.isSome:
    game.clubs[youngTeam.get].takeOffShirt(id)
    game.clubs[youngTeam.get].leaveSquad(id)
    inc game.clubs[youngTeam.get].missing
  player.callUp = inNationalTeam
  if task == SquadTask.replaceMissing:
    game.please(id, usualPleasure, random)
    dec game.clubs[team].missing

func withdraw*(game: var Game; id: PlayerId; task: SquadTask) =
  ## Let him go. Somebody else may come for him if he is injured.
  template player: untyped = game.players[id]
  template team: untyped = game.clubs[player.nation.get]
  team.takeOffShirt(id)
  team.leaveSquad(id)
  if task == SquadTask.replaceMissing and player.daysInjured != 0:
    player.callUp = sentHomeInjured
    inc team.missing
