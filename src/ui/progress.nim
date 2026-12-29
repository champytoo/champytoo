## The page of a team's way through a league: its place in the table after each match.

import std/options
import ../sim/games
import ../sim/competitions/tables
import bars, languages, page

type Scale = object
  ## Where the numbers from 1 to `count` are on the page.
  start, step, count: int

const
  graphArea = area(20, 110, 601, 311)
  graphMargin = 27 ## for the numbers beside it
  halfwayFrom = 10 ## a longer scale has a number in the middle too
  labelDistance = 4
  labelRise = 4 ## of a number beside its line

func scaleFor(stretch: Stretch; count: int): Scale =
  ## As large as whole pixels for each step allow, in the middle.
  let step = (stretch.size - 1 - graphMargin) div (count - 1)
  let unused = stretch.size - step * (count - 1)
  Scale(start: stretch.start + unused div 2, step: step, count: count)

func at(scale: Scale; number: int): int = scale.start + (number - 1) * scale.step

func ending(scale: Scale): int = scale.at(scale.count)

func labels(scale: Scale): seq[int] =
  ## Which numbers are written.
  result.add 1
  if scale.count >= halfwayFrom: result.add (scale.count + 1) div 2
  result.add scale.count

func addGrid(page: var Page; matches, places: Scale) =
  for match in 1 .. matches.count:
    page.addLine(matches.at(match), places.start, matches.at(match), places.ending, darkBlue)
  for place in 1 .. places.count:
    page.addLine(matches.start, places.at(place), matches.ending, places.at(place), darkBlue)

func addLabels(page: var Page; matches, places: Scale) =
  let look = Style(size: tiny, color: silver)
  for place in places.labels:
    let width = page.lettering.width($place, tiny)
    page.writeAt(matches.start - width - labelDistance, places.at(place) - labelRise, $place, look)
  for match in matches.labels:
    let width = page.lettering.width($match, tiny)
    page.writeAt(matches.at(match) - width div 2, places.ending + labelDistance, $match, look)

func addProgress(page: var Page; matches, places: Scale; line: Standing) =
  ## The line from place to place. Matches that are still to come have none.
  var last = none((int, int))
  for match in 1 .. matches.count:
    if line.positions[match] == 0: continue
    let point = (matches.at(match), places.at(line.positions[match]))
    let start = last.get(point)
    page.addLine(start[0], start[1], point[0], point[1], lightCyan)
    last = some(point)

func progressPage*(lettering: Lettering; game: Game; competition: CompetitionId;
                   table: LeagueTable; line: Standing): Page =
  let club = game.clubs[line.club]
  result = newPage(lettering, anyPhoto)
  result.addTitle(club.englishLongName, club.homeColors)
  result.addSubtitle(tr("{competition} Progress",
                        competition = game.competitions[competition].name))
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  let matches = graphArea.across.scaleFor(table.matches)
  let places = graphArea.down.scaleFor(table.lines.len)
  result.addShade(graphArea)
  result.addGrid(matches, places)
  result.addLabels(matches, places)
  result.addProgress(matches, places, line)
  result.addDone
