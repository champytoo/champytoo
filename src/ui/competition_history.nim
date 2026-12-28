## How a club did in a competition in each of the last seasons.

import std/[options, sequtils]
import ../sim/games
import ../sim/clubs/club_history
import awards, page, round_names, wording

const
  margin = 2
  leagueHeads = ["", "Div", "Pos", "Pld", "Won", "Drn", "Lst", "For", "Agg", "Pts"]
  cupWeights = [1, 9]
  leagueName = @["League", "History"]
  indent = "  "

func splitName(name: string): seq[string] =
  ## A name in two rows, parted at the space next to its middle, or in one if it is one word.
  if ' ' notin name: return @[name]
  let middle = name.len div 2
  for distance in 0 .. name.len:
    for place in [middle - distance, middle + distance]:
      if place in name.low .. name.high and name[place] == ' ':
        return @[name[0 ..< place], name[place + 1 .. ^1]]
  @[]

func buttonName*(competition: Competition): seq[string] =
  ## What the button to a competition says. There is one for all leagues together.
  if competition.kind == league: leagueName else: competition.name.splitName

func orDash(number: int): string = (if number == 0: "-" else: $number)

func describe(game: Game; finish: LeagueFinish): seq[string] =
  ## What stands below the heads, but for the season.
  @[if int(finish.division) == 0: "-" else: game.competitions[finish.division].code,
    if finish.position == 0: "-" else: ordinal(finish.position)] &
    @[finish.played, finish.won, finish.drawn, finish.lost, finish.goalsFor, finish.goalsAgainst,
      finish.points].map(orDash)

func addLeagueHistory(page: var Page; game: Game; history: ClubHistory; area: Area) =
  let lines = area.inside(margin).rows(history.seasons.len + 1)
  for i, column in lines[0].columns(leagueHeads.len):
    if i > 0:
      page.addButton(column, [leagueHeads[i]], none(int), style(small, black), box(gray))
  page.addSeasons(game, lines[1 .. ^1].mapIt(it.columns(leagueHeads.len)[0]))
  for i, book in history.seasons:
    let columns = lines[i + 1].columns(leagueHeads.len)
    let texts = if book.league.season.isSome: game.describe(book.league)
                else: newSeq[string](leagueHeads.len - 1)
    for number, text in texts:
      let column = columns[number + 1]
      if number < texts.high: page.writeCentered(column, [text], style(small, silver))
      else: page.addButton(column, [text], none(int), style(small, silver), box(darkBlue))

func describe(finish: CupFinish): string =
  case finish.ending
  of noEnding: ""
  of winners: indent & "Winners"
  of runnersUp: indent & "Runners up"
  of lastRound: indent & finish.round.name(fullStageForm)

func addCupHistory(page: var Page; game: Game; history: ClubHistory; id: CompetitionId;
                   area: Area) =
  let isTournament = game.competitions[id].kind == international
  let lines = area.inside(margin).rows(history.seasons.len)
  page.addSeasons(game, lines.mapIt(it.columns(cupWeights)[0]), byLastYear = isTournament)
  for i, book in history.seasons:
    let finish = book.cups[int(id)]
    if finish.season.isSome:
      page.writeLeft(lines[i].columns(cupWeights)[1], finish.describe, style(small, silver))

func addCompetitionHistory*(page: var Page; game: Game; history: ClubHistory; id: CompetitionId;
                            area: Area) =
  ## A line for each season, back from this one.
  page.addShade(area)
  if game.competitions[id].kind == league: page.addLeagueHistory(game, history, area)
  else: page.addCupHistory(game, history, id, area)
