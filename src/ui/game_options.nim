## The page of what can be decided about a game. Once the game has begun, it only shows that.

import std/options
import ../sim/games
import bars, page, paragraphs

type ChoiceText = object
  name: string
  explanation: string
  values: array[bool, string] ## as in the original, and the other way

const
  texts: array[GameChoice, ChoiceText] = [
    fullBonuses: ChoiceText(
      name: "Pay rises after success", values: ["Small", "Full"],
      explanation: "Some contracts promise a rise for a trophy or a promotion. The original " &
        "always paid the least, £100 a week. Full rises follow the standard of the competition: " &
        "up to £4,000 a week for the English title, but never more than three times the wage. " &
        "They make success expensive, and the game harder.")]
  warning = " This cannot be changed once a game has begun."
  (top, left, width, height) = (150, 60, 520, 150)
  (headHeight, rowHeight, margin) = (32, 18, 8)
  (nameWeight, valueWeight) = (3, 1)

func addChoice(page: var Page; place: Area; choice: GameChoice; isChosen, isFixed: bool) =
  let text = texts[choice]
  page.addShade(place)
  let inner = place.inside(margin)
  let head = area(inner.x, inner.y, inner.width, headHeight).columns([nameWeight, valueWeight])
  page.writeLeft(head[0], text.name, style(large, softYellow))
  page.addButton(head[1], [text.values[isChosen]],
                 if isFixed: none(int) else: some(ord(choice)), style(medium, silver),
                 box(if isFixed: gray else: darkBlue))
  page.addParagraphs(area(inner.x, inner.y + headHeight + margin, inner.width, rowHeight),
                     text.explanation & (if isFixed: "" else: warning), style(small, silver))

func gameOptionsPage*(lettering: Lettering; game: Game; choices: set[GameChoice];
                      isFixed: bool): Page =
  ## All choices. The button of each has its place among them as its number.
  result = newPage(lettering)
  result.addTitle("Game Options")
  result.addSubtitle(if isFixed: "Decided When This Game Began" else: "For New Games")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  for choice in GameChoice:
    let place = area(left, top + ord(choice) * (height + margin), width, height)
    result.addChoice(place, choice, choice in choices, isFixed)
  result.addDone
