## The page of what the player can decide: about a game, before it has begun, and about the program.

import std/options
import ../sim/games
import bars, languages, page, paragraphs, preferences

type OptionText = object
  name: string
  explanation: string
  values: array[bool, string] ## usually, and the other way

const
  firstPreferenceTarget* = 32 ## Those before are of the choices about a game.
  speedTarget* = 48
  (top, left, columnWidth, columnGap) = (56, 32, 285, 6)
  (rowHeight, rowsInColumn, choiceRows) = (92, 4, 2)
  (headHeight, lineHeight, margin) = (26, 17, 5)
  (nameWeight, valueWeight) = (7, 2)

func describe(choice: GameChoice): OptionText =
  case choice
  of fullBonuses: OptionText(
    name: tr"Pay rises after success",
    values: [tr("Small", context = "pay rises"), tr("Full", context = "pay rises")],
    explanation: tr("Some contracts promise a rise for a trophy or a promotion. The original " &
      "always paid the least, £100 a week. Full rises follow the standard of the competition: " &
      "up to £4,000 a week for the English title, but never more than three times the wage. " &
      "Success is expensive then, and the game harder."))

func describe(preference: Preference): OptionText =
  let neededGame = tr"This needs a copy of Championship Manager 2, for 95/96 or 96/97."
  let (name, explanation) = case preference
    of screenFades:
      (tr"Fade between photos",
       tr("The screen goes dark and comes back when there is another photo behind the next page, " &
          "as in the original."))
    of skillColors:
      (tr"Colors for skills",
       tr("The skills of a player go from red for poor ones, through orange and yellow, to green " &
          "for the best."))
    of crowdSounds:
      (tr"Crowd and referee",
       tr"They can be heard in matches at normal speed." & " " & neededGame)
    of spokenComments:
      (tr"Spoken comments", tr"Somebody comments on matches at normal speed." & " " & neededGame)
    of crtLook:
      (tr"Look of a CRT",
       tr("The picture has the lines, the glow and the colors of a monitor of 1997, if the " &
          "graphics card can do that."))
  OptionText(name: name, explanation: explanation,
             values: [tr("Off", context = "an option"), tr("On", context = "an option")])

func describeSpeed(): OptionText =
  OptionText(name: tr"Speed of matches",
             explanation: tr("Matches that you watch go so fast. The space bar changes it during " &
                             "one, or Select on a controller."))

func placeOf(row, rows: int): Area =
  ## The box of an option. The rows go down the left column first, and then down the right one.
  area(left + row div rowsInColumn * (columnWidth + columnGap),
       top + row mod rowsInColumn * (rowHeight + margin), columnWidth,
       rows * (rowHeight + margin) - margin)

func addOption(page: var Page; place: Area; text: OptionText; value: string; target: Option[int]) =
  ## A box with an option, whose button works if it has a target.
  page.addShade(place)
  let inner = place.inside(margin)
  let head = area(inner.x, inner.y, inner.width, headHeight).columns([nameWeight, valueWeight])
  page.writeLeft(head[0], text.name, style(medium, softYellow))
  page.addButton(head[1], [value], target, style(medium, silver),
                 box(if target.isSome: darkBlue else: gray))
  let words = area(inner.x, inner.y + headHeight + margin, inner.width, lineHeight)
  page.addParagraphs(words, text.explanation, style(small, silver),
                     mostRows = (inner.y + inner.height - words.y) div lineHeight)

func gameOptionsPage*(lettering: Lettering; game: Game; choices: set[GameChoice];
                      preferences: set[Preference]; speed: MatchSpeed; isFixed: bool): Page =
  ## All options. If the choices about the game are fixed, they are only shown.
  result = newPage(lettering)
  result.addTitle(tr"Game Options")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  var row = 0
  for choice in GameChoice:
    var text = choice.describe
    text.explanation.add " "
    text.explanation.add (if isFixed: tr"This was decided before the game began."
                          else: tr"This is for new games only.")
    result.addOption(placeOf(row, choiceRows), text, text.values[choice in choices],
                     if isFixed: none(int) else: some(ord(choice)))
    row += choiceRows
  result.addOption(placeOf(row, 1), describeSpeed(), speed.trName, some(speedTarget))
  for preference in Preference:
    inc row
    let text = preference.describe
    result.addOption(placeOf(row, 1), text, text.values[preference in preferences],
                     some(firstPreferenceTarget + ord(preference)))
  result.addDone
  result.opening.start = some(if isFixed: firstPreferenceTarget else: ord(low(GameChoice)))
