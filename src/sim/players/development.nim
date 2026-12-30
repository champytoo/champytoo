## What a season was like for all players, and what a year does to each of them.

import std/[algorithm, options]
import ../[bugs, games, players, random, teams]
import ../start/profiles
import ../transfers/shortlists
import health, skills

# --- Season review ---
# What a season was like for all players together, before each of them gets better or worse.

func wholeSeason(player: Player): PlayingRecord =
  ## What he did in all matches, also for his country.
  player.domesticSeason + player.europeanSeason + player.nationalSeason

func averageRating*(players: List[PlayerId, Player]; before: int): int =
  ## What a player got for a match on average, in hundredths. It counts as usual in the next season.
  ## If nobody has played, what was usual `before` still is.
  var all: PlayingRecord
  for player in players.items: all = all + player.wholeSeason
  all.averageRating.get(before)

func forgetWishes*(game: var Game) =
  ## Clubs that the computer leads look for players anew, and no player minds any more what his club
  ## has refused.
  for team in game.clubs.ids:
    if not game.isLedByHuman(team): game.clearShortlist(team)
  for player in game.players.items.mitems: player.refusedOffer = 0

# --- Development ---
# What a year does to a player, at the end of each season.
#
# All players are ranked by how they played. The best fifth gets much better, the last one much
# worse; the young gain by it whatever they did, and the old lose. After that, what the players
# could do before is shared out again among them in their new order, see `shareOut`: so the game
# has as many good players as before, only others.

type
  Development* = object
    ## How a year changed a player.
    change*: int ## how much better he got; below 0 for worse
    talent*: int ## what he would show now of his ability, if that had no limit
  RetirementReason* = enum
    ## Why somebody stops playing. The first that is true counts.
    staysInGame, lostAllTalent, notWanted, tooOld, tooWeak, injuredForGood, stuckAbroad,
    neverFoundClub, neverFoundFirstClub
  TalentGroup* = enum
    ## Players who are compared with each other.
    britishPlayers, otherPlayers, goalkeepers

  SharedSkill* = enum
    ## What is shared out.
    abilities, consistencies
  Levels* = array[SharedSkill, array[TalentGroup, seq[int]]]
    ## How good the players of each group are at it.
  Rated* = tuple[id: PlayerId; level: int]
    ## Somebody, and how good he is at something.

const
  fifthChanges = [4, 2, 0, -2, -4] ## from the best fifth of all players to the last
  enoughGames = 20
  unseenPenalty = 25 ## hundredths of a rating, for somebody who did not play
  keeperYears = 2 ## a goalkeeper ages later
  safeTalent = 110 ## so good that he does not think of retiring
  settledLeast = 5
  searches = 100

func bestFirst(list: openArray[Rated]): seq[Rated] =
  ## In order, where equals stay as they were.
  list.sorted(func (one, other: Rated): int = cmp(other.level, one.level))

func seasonRating(player: Player; usual: int): int =
  ## How well he played this season, in hundredths. The fewer games he had, the nearer it is to a
  ## bit less than what is usual.
  let games = min(player.wholeSeason.games, enoughGames)
  let average = player.wholeSeason.averageRating
  if average.isNone: usual - unseenPenalty
  else: ((usual - unseenPenalty) * (enoughGames - games) + average.get * games) div enoughGames

func rankBySeason*(players: List[PlayerId, Player]; usualRating: int): seq[PlayerId] =
  ## All players, from the one with the best season to the last.
  var ratings: seq[Rated]
  for id, player in players: ratings.add (id, player.seasonRating(usualRating))
  result = @[]
  for (id, _) in ratings.bestFirst: result.add id

func extraYears(player: Player): int =
  if player.isGoalkeeper: keeperYears else: 0

func drawChange(player: Player; age, rank, count: int; random: var Random): int =
  ## How much better somebody gets who has this rank among so many, from 0 on.
  let byRank = fifthChanges[rank div (count div fifthChanges.len + 1)]
  let years = age - player.extraYears - player.aging mod 3
  if years >= 32: min(byRank - 5, -2)
  elif years >= 30: min(byRank - 3, 0)
  elif age <= 24 + player.aging mod 6: byRank + random.below(6) + 3
  else: byRank

func develop*(player: var Player; age, rank, count: int; random: var Random): Development =
  ## Let a year change how good and how steady he is.
  result.change = player.drawChange(age, rank, count, random)
  result.talent = player.usualLevel + 10 * result.change
  let worst = random.below(4) + 1
  let best = mostSkill - random.below(4)
  template steadiness: untyped = player.attributes[consistency]
  steadiness = max(worst, min(best, result.change div 2 * 3 + steadiness + age div 4 - 7))
  player.ability = max(1, min(player.potential,
                              (result.talent * 20 + (mostSkill - steadiness) * 65) div 20))

func isStuckAbroad(game: Game; player: Player; age: int; development: Development): bool =
  ## Is he far from what he could be, in a country and at a club that nobody follows?
  let share = (if age < 35: 17 else: 13) + player.nationalSeason.games
  not game.isPlayed(player.club.get) and not game.isPlayed(player.nation.get) and
    development.talent * share div 10 < player.potential and development.change < 0

func findReason(game: Game; player: Player; age: int; development: Development;
                random: var Random): RetirementReason =
  ## Why he may want to stop.
  let (change, talent) = (development.change, development.talent)
  let isSettled = player.settled >= settledLeast
  if change < 0 and 10 * abs(change) > talent and age >= random.below(4) + 32: lostAllTalent
  elif change < 0 and talent < (if player.transferStatus == released: 50 else: 10) and
      not isSettled and age > 30: notWanted
  elif age >= random.below(3) + 36 + player.extraYears and talent < random.below(30) + 50: tooOld
  elif talent < 10 and not isSettled and not game.isLedByHuman(player.club.get): tooWeak
  elif player.endsCareer: injuredForGood
  elif game.isStuckAbroad(player, age, development): stuckAbroad
  elif player.club == game.freeTransfer and player.domesticSeason.games == 0 and
      player.ability < 50: neverFoundClub
  elif player.club == game.schoolboy: neverFoundFirstClub
  else: staysInGame

func decideRetirement*(game: Game; player: Player; development: Development; kept: set[Bug];
                       random: var Random): RetirementReason =
  ## Whether he stops, and why. Nobody does who is still good and healthy, or whom his club has just
  ## got. In the original nobody does either who is on the shortlist of a person. Those of the
  ## computer's clubs are empty by now.
  result = game.findReason(player, player.age(game.today.get), development, random)
  let isGood = development.talent >= safeTalent and not player.endsCareer
  let isWanted = player.suitors != 0 and endlessCareers in kept
  if isGood or isWanted or player.transferStatus == keptByClub:
    result = staysInGame

func isGivenUp*(game: Game; player: Player; development: Development): bool =
  ## Does a club that nobody follows let somebody go who has become worse than he could be? He comes
  ## from a country whose leagues are played, where others may want him.
  let share = if player.age(game.today.get) < 32: 13 else: 11
  not game.isPlayed(player.club.get) and game.isPlayed(player.nation.get) and
    player.ability * share div 10 < player.potential and development.change < 0 and
    player.transferStatus != released

func teamToTell*(game: Game; id: PlayerId): Option[ClubId] =
  ## The team of a person who has to know that a player stops. His country comes first.
  template player: untyped = game.players[id]
  let (club, nation) = (player.club.get, player.nation.get)
  if game.isLedByHuman(nation) and player.isWithCountry(game.clubs[nation], id): some(nation)
  elif game.isLedByHuman(club): some(club)
  else: none(ClubId)

func talentGroup(game: Game; player: Player): TalentGroup =
  if player.canKeepGoal: goalkeepers
  elif game.isBritish(player.nation.get): britishPlayers
  else: otherPlayers

func levelOf(player: Player; skill: SharedSkill): int =
  case skill
  of abilities: player.ability
  of consistencies: player.attributes[consistency]

func setLevel*(player: var Player; skill: SharedSkill; level: int) =
  case skill
  of abilities: player.ability = level
  of consistencies: player.attributes[consistency] = level

func noteLevels*(game: Game): Levels =
  ## How good everybody is.
  result = default(Levels)
  for player in game.players.items:
    let group = game.talentGroup(player)
    for skill in SharedSkill: result[skill][group].add player.levelOf(skill)

func listLevels*(game: Game; group: TalentGroup; skill: SharedSkill): seq[Rated] =
  ## The same for one group, with who it is.
  result = @[]
  for id, player in game.players:
    if game.talentGroup(player) == group: result.add (id, player.levelOf(skill))

func shareOut*(levels: openArray[Rated]; before: openArray[int]): seq[Rated] =
  ## Give the best player the highest of the numbers that there were before, and so on.
  result = levels.bestFirst
  let numbers = before.sorted(Descending)
  result.setLen(min(result.len, numbers.len))
  for i, item in result.mpairs: item.level = numbers[i]

func updateUsualLevel*(player: var Player) =
  ## Work out what he mostly shows of his ability. A steady player has more good days.
  let steadiness = player.attributes[consistency]
  player.usualLevel = (player.ability * steadiness +
                       player.ability.onBadDay * (mostSkill - steadiness)) div mostSkill

func canSwap(game: Game; one, other: Profile): bool =
  ## Are the two about as good, and can each be as good as the other?
  abs(one.ability - other.ability) in 5 .. 15 and
    one.ability <= other.potential and other.ability <= one.potential and
    game.isBritish(one.nation.get) == game.isBritish(other.nation.get)

func drawSwap*(game: Game; others: Others; random: var Random): Option[array[2, PlayerId]] =
  ## On one day in ten, two players who become as good as each other was. The last search is always
  ## in vain.
  if not random.isOneIn(10): return
  for search in 1 .. searches:
    let one = PlayerId(random.below(others.count))
    let other = PlayerId(random.below(others.count))
    if one != other and game.canSwap(others.look(one), others.look(other)):
      return if search < searches: some([one, other]) else: none(array[2, PlayerId])
  none(array[2, PlayerId])
