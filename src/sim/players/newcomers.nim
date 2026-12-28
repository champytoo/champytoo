## Young players who come up in the place of those who have retired.
##
## The newcomer takes over the number of the one before him, and with it what that one was born
## with: his country, his places in the team and what he can become.

import ../[games, random, teams]
import ../teams/squad_changes
import injuries

const
  adult = 19 ## who has no club then looks for one, and is no schoolboy
  youngest = 16
  searchLength = 301 ## clubs

type Search = enum
  ## Where a newcomer looks for a club, one after the other. The first search is always in vain.
  nowhere, inOwnCountry, inRegion

func leaveTeams*(game: var Game; id: PlayerId) =
  ## Nobody counts on a retired player any more: his club, his country, and himself as a manager.
  template player: untyped = game.players[id]
  let (club, nation) = (player.club.get, player.nation.get)
  (player.caps, player.goals) = (0, 0)
  player.callUp = notCalledUp
  for team in [club, nation]:
    game.clubs[team].takeOffShirt(id)
    game.clubs[team].leaveSquad(id)
  game.rateSquad(club)
  if player.manager.isSome: game.managers[player.manager.get].player = none(PlayerId)
  player.manager = none(ManagerId)
  player.settled = 0

func drawBirth*(game: Game; id: PlayerId; playerCount: int; random: var Random): Date =
  ## When a newcomer was born, in the same month as any of so many players. Where leagues are played
  ## he is about 18. Elsewhere he is the younger the older the player before him was.
  template player: untyped = game.players[id]
  let today = game.today.get
  let age = if game.isPlayed(player.nation.get): 17 + random.below(5)
            else: 56 - player.age(today)
  result.year = today.year - age
  result.month = game.players[PlayerId(random.below(playerCount))].born.month
  result.day = random.below(monthDays(result.year, result.month)) + 1
  while result.yearsUntil(today) < youngest: dec result.year

func isFound(game: Game; club, nation: ClubId; search: Search): bool =
  let country = game.clubs[club].nation
  case search
  of nowhere: false
  of inOwnCountry: country == some(nation)
  of inRegion: country.isSome and game.clubs[country.get].region == game.clubs[nation].region

func isPossible(game: Game; club: ClubId; random: var Random): bool =
  ## Is it a club outside of the leagues that are played, with room for a newcomer?
  not game.isNational(club) and not game.isPlayed(club) and game.isReal(club) and
    game.clubs[club].squadSize < fullSquad - random.below(20)

func findClub(game: Game; nation: ClubId; random: var Random): ClubId =
  ## The best of some clubs that happen to be looking for somebody.
  for search in Search:
    var best = none(ClubId)
    for time in 1 .. searchLength:
      let club = ClubId(random.below(game.clubs.len))
      if not game.isPossible(club, random): continue
      if best.isSome and game.clubs[club].standing <= game.clubs[best.get].standing: continue
      if game.isFound(club, nation, search): best = some(club)
    if best.isSome: return best.get
  game.minorTeam.get

func looksForClub(game: Game; nation: ClubId; random: var Random): bool =
  ## Does a newcomer wait for one of the leagues that are played? All do from countries that have
  ## them, and many from the neighbours of England and Scotland.
  let (english, scottish) = (game.leagues[england], game.leagues[scotland])
  game.isPlayed(nation) or
    english.isPlayed and nation == scottish.nations[0] and random.isOneIn(2) or
    scottish.isPlayed and nation in english.nations[2 .. 3] and random.isOneIn(3)

func joinFirstClub*(game: var Game; id: PlayerId; random: var Random) =
  ## Find the first club of a newcomer.
  template player: untyped = game.players[id]
  let nation = player.nation.get
  if game.looksForClub(nation, random):
    player.club = if player.age(game.today.get) < adult: game.schoolboy else: game.freeTransfer
  else:
    let club = game.findClub(nation, random)
    player.club = some(club)
    game.enterSquad(club, id)
  game.rateSquad(player.club.get)

func hasContract*(game: Game; club: ClubId): bool =
  ## Does a newcomer sign one there? Those without a club do not, but with an unknown club they do.
  some(club) notin [game.schoolboy, game.freeTransfer, game.nonLeague, game.retired]

func forgetPast*(game: Game; player: var Player) =
  ## A newcomer has done nothing yet, and nobody knows him.
  player.ability = 0
  player.reputation = 0
  player.isContractOver = true
  player.askingPrice = 0
  player.isPriceFixed = false
  player.refusedOffer = 0
  player.transferStatus = if player.club in [game.schoolboy, game.freeTransfer]: released
                          else: undecided
  player.isOnLoan = false
  player.weakSpot = noInjury
  player.daysInjured = 0
  player.endsCareer = false
  for ban in player.bans.mitems: ban.matches = 0
  player.season = PlayingRecord()
  player.domesticSeason = PlayingRecord()
  player.europeanSeason = PlayingRecord()
  player.nationalSeason = PlayingRecord()
