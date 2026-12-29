## The parts of a player's page about what he did in his matches: this season, and before.

import std/options
import ../sim/games
import ../sim/players/careers
import languages, months, page, rating, transfers

type CareerView* = object
  ## A page of a player's career.
  career*: Career
  shown*: int ## the number of the page, from 1
  hasEmptyPage*: bool ## whether a page without seasons comes when the last one is full

const
  heads = [english"Apps", english"Goals", english"Assts", english"MoM", english"Yel", english"Red",
           english"Dsp", english"AvR"]
  listMargin = 2
  seasonArea = area(20, 360, 601, 76)
  seasonWeights = [4, 3, 1, 1, 1, 1, 1, 1, 1, 1]
  firstSeasonColumn = 2 ## with a head
  careerArea = area(20, 170, 601, 266)
  careerWeights = [4, 12, 5, 3, 3, 3, 3, 3, 3, 3, 3]
  firstCareerColumn = 3
  seasonsPerPage = 12
  missing = "-"
  noRating = "----"

func addHeads(page: var Page; columns: openArray[Area]) =
  for i, column in columns:
    page.addButton(column, [heads[i].tr], none(int), style(tiny, silver), box(gray))

func addNumbers(page: var Page; columns: openArray[Area]; numbers: openArray[string];
                color: PaletteColor) =
  for i, number in numbers: page.writeCentered(columns[i], [number], style(small, color))

func addRating(page: var Page; area: Area; record: PlayingRecord; color: PaletteColor) =
  ## The average rating, or dashes without one.
  let rating = record.averageRating
  let isKnown = rating.isSome and record.ratingSum != 0
  page.addButton(area, [if isKnown: describeRating(rating.get) else: noRating], none(int),
                 style(small, if isKnown: color else: black), box(darkBlue))

func numbersOf(record: PlayingRecord; goals: int): seq[string] =
  ## What stands below the heads, but for the rating.
  @[$record.games, $goals, $record.assists, $record.bestMan, $record.yellowCards,
    $record.redCards, $record.discipline]

func addSeasonRecord*(page: var Page; player: Player) =
  ## What he did this season. Only domestic matches have disciplinary points.
  page.addShade(seasonArea)
  let lines = seasonArea.inside(listMargin).rows(4)
  let headLine = lines[0].columns(seasonWeights)
  page.writeLeft(headLine[0], " " & tr"Stats this season", style(small, paleGray))
  page.addHeads(headLine[firstSeasonColumn .. ^1])
  for i, (name, record) in {tr"Domestic": player.domesticSeason,
                            tr"European": player.europeanSeason,
                            tr"International": player.nationalSeason}:
    let columns = lines[i + 1].columns(seasonWeights)
    page.writeLeft(columns[0], " " & name, style(small, softYellow))
    var numbers = record.numbersOf(record.goals)
    if i > 0: numbers[^1] = missing
    page.addNumbers(columns[firstSeasonColumn .. ^1], numbers, cyan)
    page.addRating(columns[^1], record, softYellow)

func pageCount*(view: CareerView): int =
  let count = view.career.len + (if view.hasEmptyPage: 1 else: 0)
  max(1, (count + seasonsPerPage - 1) div seasonsPerPage)

func addSeason(page: var Page; game: Game; player: Player; season: CareerSeason;
               columns: seq[Area]) =
  ## A line of the career. Of seasons before the game began, little is known.
  page.addButton(columns[0], [describeSeason(season.year)], none(int), style(small, cyan),
                 box(darkBlue))
  let club = if season.club.isSome: game.clubs[season.club.get].englishShortName else: tr"Unknown"
  page.writeLeft(columns[1], "  " & club, style(small, silver))
  if season.isArrival:
    let mark = tr("p/x", context = "a player is a part of the price")
    page.writeLeft(columns[2], season.arrival.describeFee(exchangeMark = mark), style(small, gold))
  var numbers = season.record.numbersOf(season.realGoals(player))
  if season.year < game.firstSeason:
    for number in numbers.toOpenArray(2, numbers.high).mitems: number = missing
  page.addNumbers(columns[firstCareerColumn .. ^1], numbers, gold)
  page.addRating(columns[^1], season.record, cyan)

func addTotal(page: var Page; player: Player; career: Career; columns: seq[Area]) =
  page.addButton(columns[0], [tr"Total"], none(int), style(small, black), box(lightGray))
  page.writeLeft(columns[1], "  " & tr"All clubs", style(small, silver))
  page.addNumbers(columns[firstCareerColumn .. ^1],
                  [$career.countGames, $career.countGoals(player)], silver)
  page.addButton(columns[^1], [noRating], none(int), style(small, black), box(darkBlue))

func addCareer*(page: var Page; game: Game; player: Player; view: CareerView) =
  ## Some of his seasons, and what he did in all.
  if view.pageCount > 1: page.addPageCount(view.shown, view.pageCount)
  page.addShade(careerArea)
  let lines = careerArea.inside(listMargin).rows(seasonsPerPage + 2)
  page.addHeads(lines[0].columns(careerWeights)[firstCareerColumn .. ^1])
  let first = (view.shown - 1) * seasonsPerPage
  let count = clamp(view.career.len - first, 0, seasonsPerPage)
  for i in 0 ..< count:
    page.addSeason(game, player, view.career[first + i], lines[i + 1].columns(careerWeights))
  page.addTotal(player, view.career, lines[count + 1].columns(careerWeights))
