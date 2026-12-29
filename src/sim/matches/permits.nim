## In which matches a player may play: he may be banned, or have played for others.

import std/options
import ../[games, teams]
import ../competitions/[competition_ranks, fixtures]
import ../players/bans
import ../teams/[availability, squads]
import matches

# --- Eligibility ---
# In which competitions a player may play for a new club.

type
  Eligibility* = enum
    ## Whether a player may play in a competition.
    isFree, hasPlayed ## for the club where he is now
    isOutThisSeason ## he has played for another club, or came too late
    waitsForQuarterFinal, waitsForNextSeason
  Eligibilities* = array[mostCompetitions, Eligibility] ## for the first competitions
  EuropeanCups* = set[0 .. high(Eligibilities)] ## those in which a club takes part

func isTooLateForSeason*(game: Game): bool =
  ## Is it after the last day on which players may change clubs before the end of a season?
  Date(year: game.season + 1, month: 4, day: 1) < game.today.get

func waitForCup(game: Game; competition: CompetitionId): Eligibility =
  ## What a European competition says about a player who comes now. After the middle of January he
  ## cannot be named for its last rounds any more.
  let today = game.today.get
  if today <= Date(year: game.season, month: 8, day: 1): isFree
  elif Date(year: game.season + 1, month: 1, day: 15) < today or
      competition in game.withoutLateRounds: isOutThisSeason
  else: waitsForQuarterFinal

func changeClub*(game: Game; eligibilities: var Eligibilities; cups: EuropeanCups):
                 seq[CompetitionId] =
  ## A player goes to a club that takes part in some European cups. Returns those in which he cannot
  ## play at once.
  let isTooLate = game.isTooLateForSeason
  result = @[]
  for number, own in eligibilities.mpairs:
    let id = CompetitionId(number)
    let kind = if number < game.competitions.len: game.competitions[id].kind else: league
    if kind == international: continue
    if isTooLate: own = waitsForNextSeason
    elif own == hasPlayed: own = isOutThisSeason
    elif kind == european and number in cups:
      let waiting = game.waitForCup(id)
      if waiting != isFree:
        own = waiting
        result.add id

# --- Permits ---
# Whether a player is there for a match: he may be banned, have played for others in the same cup,
# or be away with his country.

const daysAway = 2 ## before a match of his country

func banIn*(game: Game; player: Player; competition: Option[CompetitionId]): BanState =
  ## In a match of a competition, or in the league if none is given. Nobody is banned from friendly
  ## matches.
  if competition.isSome and competition.get in game.friendlies: return notBanned
  let kind = if competition.isSome: game.competitions[competition.get].banKind else: domesticBan
  player.bans[kind].state(game.today.get)

func banIn*(game: Game; id: PlayerId; competition: Option[CompetitionId]): BanState =
  game.banIn(game.players[id], competition)

func isStrict(game: Game; id: CompetitionId): bool =
  ## May a player be there for only one club each season?
  case game.competitions[id].kind
  of european: true
  of domesticCup: not game.isPlayoff(id, 0) and id != game.famous[italianCup]
  of league, international: false

func findCupBar*(game: Game; id: PlayerId; team: ClubId; competition: CompetitionId;
                 eligibility: Eligibility; isOwnClubEntered: bool): Option[Notice] =
  ## Why a player of a team is not allowed in a competition. Somebody on loan is not if his own club
  ## is in it, too.
  if competition in game.friendlies: none(Notice)
  elif eligibility == waitsForNextSeason: some(justMoved)
  elif not game.isStrict(competition): none(Notice)
  elif eligibility > hasPlayed or game.isBorrowed(team, game.players[id]) and isOwnClubEntered:
    some(cupTied)
  else: none(Notice)

func isAwayWithCountry*(game: Game; id: PlayerId; under21: Option[ClubId];
                        fixturesOn: FixturesOn): bool =
  ## Has his country called him for a match in the next days? For a friendly one he does not leave
  ## a club that needs him now, unless it is for the team under 21, which is given then.
  template player: untyped = game.players[id]
  let team = under21.get(player.nation.get)
  if some(id) notin game.clubs[team].squad[0 ..< game.clubs[team].squadSize]: return false
  template playsSoon(team: ClubId; friendly: Option[bool]): bool =
    let search = FixtureSearch(club: some(team), isFriendly: friendly)
    search.findNext(game.today.get, forward, some(daysAway), game, fixturesOn).fixture.isSome
  let isNeeded = not game.clubs[team].isUnder21 and playsSoon(player.club.get, some(false)) and
    game.banIn(id, game.clubs[player.club.get].division) == notBanned
  team.playsSoon(if isNeeded: some(false) else: none(bool))

func canStandIn*(game: Game; id: PlayerId; team: ClubId; match: Match; cupBar: Option[Notice];
                 ban: BanState): bool =
  ## Can a player of a team play in a match, for all that is known when nobody was named yet? A
  ## team with too few of those gets others for the match.
  template player: untyped = game.players[id]
  let competition = match.competition.get
  let isGuest = player.isOnLoan and player.loanClub == some(team) and not game.isNational(team)
  let opponent = match.teams[match.findSide(team).get.other].club
  player.daysInjured == 0 and cupBar.isNone and ban != bannedNow and
    (game.competitions[competition].foreigners >= anyForeigners or
     not game.isForeigner(player, team)) and
    not (isGuest and player.club == opponent)
