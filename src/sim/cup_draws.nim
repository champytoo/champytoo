## The draw of a cup: who is in it, in which order, and who meets whom.

import std/options
import games, random, round_robin, swap_sorting

type
  Contender* = object
    ## A team in a draw. If its last match has to be replayed, it may still be the other one.
    team*, other*: Option[ClubId]
  Tie* = object
    home*, away*: Contender
    isArranged*: bool ## is its match in the calendar, or was it played?
  Rank* = Option[tuple[division, line: int]]
    ## Where a club is in the leagues, the best division first. None if it is in none of them.

func isKnown(contender: Contender): bool = contender.team.isSome and contender.other.isNone

func isReady*(tie: Tie): bool =
  ## Can its match be arranged?
  not tie.isArranged and tie.home.isKnown and tie.away.isKnown

func keepDrawn*(tie: Tie): Contender =
  ## Who plays on after a tie: the winner, who is at home then, or one of both.
  Contender(team: tie.home.team, other: tie.away.team)

func placeLastSeason(game: Game; club: Club; division: CompetitionId): int =
  ## Where a club was in its division. Who came down is before all others, who came up behind them.
  const (cameDown, cameUp) = (-1, 100)
  if club.lastDivision == some(division): return club.lastPosition
  if club.lastDivision.isNone: return cameDown
  let last = club.lastDivision.get
  for (country, playoffs) in [(netherlands, dutchPlayoffs), (belgium, belgianPlayoffs)]:
    if club.nation == some(game.leagues[country].nations[0]) and last == game.famous[playoffs]:
      return cameUp
  if int(last) > int(division): cameUp else: cameDown

func orderByLastSeason*(game: Game; clubs: seq[ClubId]; division: CompetitionId): seq[ClubId] =
  ## The clubs of a division in the order in which a cup counts them.
  var places: seq[tuple[club: ClubId, place: int]]
  for club in clubs: places.add (club, game.placeLastSeason(game.clubs[club], division))
  places.sortBySwapping(proc (one, other: tuple[club: ClubId, place: int]): bool =
    one.place < other.place)
  for entry in places: result.add entry.club

func isBetter(one, other: Rank): bool =
  one.isSome and (other.isNone or one.get < other.get)

func drawTies*(contenders: seq[Contender]; random: var Random): seq[Tie] =
  ## Draw everybody, always the home team first. Who is left alone has no match.
  var teams, drawn: seq[ClubId]
  for contender in contenders: teams.add contender.team.get
  for _ in 1 .. teams.len div 2:
    let home = teams.drawOne(drawn, random)
    let away = teams.drawOne(drawn, random)
    result.add Tie(home: contenders[teams.find(home)], away: contenders[teams.find(away)])

func letLowerPlayAtHome*(tie: var Tie; home, away: Rank) =
  if home.isBetter(away): swap(tie.home, tie.away)
