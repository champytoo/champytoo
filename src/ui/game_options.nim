## The page of what the player can decide: about a game, before it has begun, and about the program.

import std/options
import ../sim/games
import bars, page, paragraphs, preferences

type OptionText = object
  name: string
  explanation: string
  values: array[bool, string] ## usually, and the other way

const
  firstPreferenceTarget* = 32 ## Those before are of the choices about a game.
  speedTarget* = 48
  choiceTexts: array[GameChoice, OptionText] = [
    fullBonuses: OptionText(
      name: "Pay rises after success", values: ["Small", "Full"],
      explanation: "Some contracts promise a rise for a trophy or a promotion. The original " &
        "always paid the least, £100 a week. Full rises follow the standard of the competition: " &
        "up to £4,000 a week for the English title, but never more than three times the wage. " &
        "They make success expensive, and the game harder.")]
  preferenceTexts: array[Preference, OptionText] = [
    screenFades: OptionText(
      name: "Fade between photos", values: ["Off", "On"],
      explanation: "When there is another photo behind the next page, the screen goes dark for a " &
        "moment and comes back, as in the original. You can change this at any time."),
    skillColors: OptionText(
      name: "Colors for skills", values: ["Off", "On"],
      explanation: "The page of a player shows how good each skill is: poor ones are red, then " &
        "come orange and yellow, and the best are green.")]
  speedText = OptionText(
    name: "Speed of matches",
    explanation: "How fast a match goes that you watch. The space bar changes it during a " &
      "match, or Select on a controller. The next match begins with the speed used last.")
  warning = " This is for new games, and cannot be changed once a game has begun."
  pastWarning = " This was decided before the game began."
  (top, left, width) = (56, 60, 520)
  (choiceHeight, preferenceHeight) = (134, 78)
  (headHeight, rowHeight, margin) = (28, 18, 6)
  (nameWeight, valueWeight) = (3, 1)

func addOption(page: var Page; place: Area; text: OptionText; value: string; target: Option[int]) =
  ## A box with an option, whose button works if it has a target.
  page.addShade(place)
  let inner = place.inside(margin)
  let head = area(inner.x, inner.y, inner.width, headHeight).columns([nameWeight, valueWeight])
  page.writeLeft(head[0], text.name, style(large, softYellow))
  page.addButton(head[1], [value], target, style(medium, silver),
                 box(if target.isSome: darkBlue else: gray))
  page.addParagraphs(area(inner.x, inner.y + headHeight + margin, inner.width, rowHeight),
                     text.explanation, style(small, silver))

func gameOptionsPage*(lettering: Lettering; game: Game; choices: set[GameChoice];
                      preferences: set[Preference]; speed: MatchSpeed; isFixed: bool): Page =
  ## All options. If the choices about the game are fixed, they are only shown.
  result = newPage(lettering)
  result.addTitle("Game Options")
  if game.today.isSome: result.addDate(game.weekday, game.today.get)
  var place = area(left, top, width, choiceHeight)
  for choice in GameChoice:
    var text = choiceTexts[choice]
    text.explanation.add (if isFixed: pastWarning else: warning)
    result.addOption(place, text, text.values[choice in choices],
                     if isFixed: none(int) else: some(ord(choice)))
    place.y += choiceHeight + margin
  place.height = preferenceHeight
  for preference in Preference:
    let text = preferenceTexts[preference]
    result.addOption(place, text, text.values[preference in preferences],
                     some(firstPreferenceTarget + ord(preference)))
    place.y += preferenceHeight + margin
  result.addOption(place, speedText, $speed, some(speedTarget))
  result.addDone
  result.opening.start = some(if isFixed: firstPreferenceTarget else: ord(low(GameChoice)))
