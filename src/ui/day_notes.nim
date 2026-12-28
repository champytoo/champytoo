## Small notes at the upper right edge of whatever page is shown, while the days go by.

import ../sim/calendar
import ../sim/competitions/fixtures
import lettering, page, wording

const
  rightEdge = 635
  resultY = 57
  leastWidth = 200
  resultHeight = 18
  margin = 20

type Note* = object
  ## A note, and the place where it is.
  page*: Page
  area*: Area

func showDay*(lettering: Lettering; date: Date): Note =
  ## The day that begins.
  result = Note(page: newPage(lettering), area: dateArea)
  result.page.addDate(date.weekday, date)

func showProgress*(lettering: Lettering; date: Date; percent: int): Note =
  ## How much of the day is over.
  result = Note(page: newPage(lettering), area: dateArea)
  result.page.addNote(dateArea, date.shortDate & " / " & $percent & "%")

func showResult*(lettering: Lettering; names: array[MatchSide, string];
                 goals: array[MatchSide, int]): Note =
  ## How a match has ended.
  let text = names[homeSide] & " " & $goals[homeSide] & " " & names[awaySide] & " " &
    $goals[awaySide]
  let width = max(leastWidth, lettering.width(text, tiny) + margin)
  result = Note(page: newPage(lettering), area: area(rightEdge - width, resultY, width,
                                                     resultHeight))
  result.page.addNote(result.area, text)
