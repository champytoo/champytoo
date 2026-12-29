## The page with everybody that was drawn for a round of a cup.

import std/options
import ../sim/[games, teams]
import ../sim/competitions/[competition_ranks, cup_draws]
import day_fixtures, languages, list_pages, page, round_names

type SideCells = object
  ## Where one of the two teams of a match goes.
  code, name, country: Area

const
  weights = [3, 1, 10, 3, 3, 10, 3, 1, 3]
  versus = 4 ## the cell between the teams
  firstTarget = 2 ## those of the next row are two higher

func nameContender(game: Game; contender: Contender): string =
  ## Its name, or two while a replay has to decide.
  result = game.clubs[contender.team.get].englishShortName
  if contender.other.isSome:
    result.add "/" & game.clubs[contender.other.get].englishShortName

func isOwn(game: Game; contender: Contender): bool =
  ## Does a person lead the team, or one of both?
  for team in [contender.team, contender.other]:
    if team.isSome and game.isLedByHuman(team.get): return true
  false

func addContender(page: var Page; game: Game; kind: CompetitionKind; contender: Contender;
                  number: int; cells: SideCells) =
  ## A team, with its division in a domestic cup and its country in a European one.
  let isDecided = contender.team.isSome and contender.other.isNone
  var code = ""
  if isDecided and kind in {league, domesticCup}:
    let division = game.clubs[contender.team.get].division
    if division.isSome: code = game.competitions[division.get].code
  page.addButton(cells.code, [code], none(int), style(tiny, cyan), box(darkBlue))
  if contender.team.isNone: return
  var name = cells.name
  if kind != european: name.width += cells.country.width
  if isDecided: page.addTarget(number, name, club = contender.team)
  page.writeLeft(name, game.nameContender(contender),
                 style(large, if game.isOwn(contender): softYellow else: silver))
  if isDecided and kind == european:
    page.writeCentered(cells.country, [game.countryCode(contender.team.get)], style(small, orange))

func drawPage*(lettering: Lettering; game: Game; competition: CompetitionId; ties: seq[Tie];
               pages: Pages): Page =
  ## A dozen of the matches.
  let number = game.competitions[competition].currentRound
  let name = game.round(competition, number).name(fullStageForm)
  let subtitle = if game.isFinal(competition, number): trCount(1, "{round} Fixture",
                                                               "{round} Fixtures", round = name)
                 else: tr("{round} Draw", round = name)
  result = listPage(lettering, game, competition, subtitle, pages)
  let kind = game.competitions[competition].kind
  let shown = pages.rowsShown(ties.len)
  for i in shown:
    let line = i - shown.a
    let cells = weights.cells(line)
    result.addContender(game, kind, ties[i].home, firstTarget + 2 * line,
                        SideCells(code: cells[0], name: cells[2], country: cells[3]))
    result.writeCentered(cells[versus], ["v"], style(large, lightCyan))
    result.addContender(game, kind, ties[i].away, firstTarget + 2 * line + 1,
                        SideCells(code: cells[8], name: cells[5], country: cells[6]))
