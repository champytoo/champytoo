## The pages of what the player can decide: about a game, before it begins, and about the program.

import std/options
import ../sim/games
import controls, languages, menus, page, page_parts, preferences

type OptionText = object
  name: string
  explanation: string
  values: array[bool, string] ## usually, and the other way

const
  firstPreferenceTarget* = 32 ## Those before are of the choices about a game.
  speedTarget* = 48
  crtTarget* = 49
  photosTarget* = 50
  (top, left, columnWidth, columnGap) = (56, 32, 285, 6)
  choiceRows = 2 ## An option about a game is as high as two others.
  rowHeights = [70, 70, 70, 82, 70] ## The fourth one has room for another line of text.
  (headHeight, lineHeight, margin) = (26, 15, 5)
  (nameWeight, valueWeight) = (12, 5)
  besideValue = 8 ## at least, between the text of a button and its sides

func describe(choice: GameChoice): OptionText =
  case choice
  of fullBonuses: OptionText(
    name: tr"Pay rises after success",
    values: [tr("Original", context = "pay rises"), tr("Full", context = "pay rises")],
    explanation: tr("Some contracts promise a rise for a trophy or a promotion. In the original " &
      "it is always £100 a week. Full rises follow the standard of the competition: up to " &
      "£4,000 a week for the English title, but never more than three times the wage. That " &
      "makes the game harder."))
  of allPlayers: OptionText(
    name: tr"Player count",
    values: [tr("Original", context = "player count"),
             tr("All", context = "player count")],
    explanation: tr("Original: up to 5,000 with one league, 7,400 with two, 9,900 with three, " &
      "14,800 with five, and 16,600 with all nine. With All, every player in the database makes " &
      "it into the game."))

func describe(preference: Preference; isMissing: bool): OptionText =
  ## Sounds may be missing.
  let (name, explanation) = case preference
    of screenFades: ("", "") # on the page about photos
    of skillColors:
      (tr"Color-coded player skills",
       tr"From red for poor skills, through orange and yellow, to green for the best.")
    of crowdSounds:
      (tr"Crowd and referee sounds",
       tr"In faster matches, only the murmur of the crowd can be heard.")
    of spokenComments:
      (tr"Spoken commentary",
       tr("Only heard at normal match speed. Extra includes commentary that was " &
         "recorded but never used in the original."))
    of extraComments: ("", "") # with the others
  let advice = tr("Needs Championship Manager 2, 95/96 or 96/97. Add it with <{button}>.",
                  button = importDataItem.trName)
  OptionText(name: name, explanation: if isMissing: advice else: explanation,
             values: [tr("Off", context = "an option"), tr("On", context = "an option")])

func describeSpeed(): OptionText =
  OptionText(name: tr"Match speed",
             explanation: tr"During a match, the space bar changes it, or Select on a controller.")

func describePhotos(): OptionText =
  OptionText(name: tr"Background photos",
             explanation: tr"Use the photos from your preferred CM2 version.")

func describeCrt(isSupported: bool): OptionText =
  OptionText(name: tr"CRT effects",
             explanation: if isSupported: tr"Render the game the way a 1997 monitor would."
                          else: tr"Needs a graphics card with Metal, Vulkan or DirectX 12.")

func placeOf(row, rows: int): Area =
  ## The box of an option. The rows go down the left column first, and then down the right one.
  let first = row mod rowHeights.len
  var (y, height) = (top, -margin)
  for i in 0 ..< first: y += rowHeights[i] + margin
  for i in first ..< first + rows: height += rowHeights[i] + margin
  area(left + row div rowHeights.len * (columnWidth + columnGap), y, columnWidth, height)

func addOption(page: var Page; place: Area; text: OptionText; value: string; target: Option[int]) =
  ## A box with an option, whose button works if it has a target. The button is wider if its text
  ## needs that.
  page.addShade(place)
  let inner = place.inside(margin)
  let head = area(inner.x, inner.y, inner.width, headHeight).columns([nameWeight, valueWeight])
  let more = max(0, page.lettering.width(value, medium) + 2 * besideValue - head[1].width)
  let (name, button) = (head[0], head[1])
  page.writeLeft(area(name.x, name.y, name.width - more, name.height), text.name,
                 style(medium, softYellow))
  page.addButton(area(button.x - more, button.y, button.width + more, button.height),
                 [value], target, style(medium, silver),
                 box(if target.isSome: darkBlue else: gray))
  let words = area(inner.x, inner.y + headHeight + 3, inner.width, lineHeight)
  page.addParagraphs(words, text.explanation, style(small, silver),
                     mostRows = (place.y + place.height - words.y) div lineHeight)

func gameOptionsPage*(lettering: Lettering; game: Game; choices: set[GameChoice];
                      preferences, sounds: set[Preference]; speed: MatchSpeed;
                      look: Option[CrtLook]; isFixed: bool): Page =
  ## All options. If the choices about the game are fixed, they are only shown. Of the sounds only
  ## those can be chosen that there are. There is no `look` if the graphics card cannot do any.
  result = newPage(lettering)
  result.addTitle(tr"Game Options")
  result.addToday(game)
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
  inc row
  result.addOption(placeOf(row, 1), describePhotos(), tr("Change", context = "a button"),
                   some(photosTarget))
  for preference in Preference:
    if preference in {screenFades, extraComments}: continue
    inc row
    let isMissing = preference in soundPreferences - sounds
    let text = preference.describe(isMissing)
    let isOn = preference in preferences and not isMissing
    let value = if preference == spokenComments and isOn:
                  if extraComments in preferences: tr("Extra", context = "spoken commentary")
                  else: tr("Original", context = "spoken commentary")
                else: text.values[isOn]
    result.addOption(placeOf(row, 1), text, value,
                     if isMissing: none(int) else: some(firstPreferenceTarget + ord(preference)))
  result.addOption(placeOf(row + 1, 1), describeCrt(look.isSome), look.get(noLook).trName,
                   if look.isSome: some(crtTarget) else: none(int))
  let first = result.targets[0].number
  result.addDone
  result.opening.start = some(first)

func photosView*(photos: seq[string]; current: string; fades: bool): PickView =
  ## The names of the collections, and below them whether the screen goes dark between two photos.
  result = PickView(title: tr"Background Photos", subtitle: tr"Choose the Photos behind the Pages",
    advice: tr("You can add more with <{button}> in the first menu.",
               button = importDataItem.trName))
  for name in photos:
    let isShown = name == current
    result.rows.add PickRow(name: name, isMarked: isShown, note: if isShown: tr"In Use" else: "")
  result.rows.add PickRow(name: tr"Fade between photos, as in the original",
                          note: if fades: tr("On", context = "an option")
                                else: tr("Off", context = "an option"))

# --- The look of a CRT ---
# A page of its own, on which the player sees at once what each click does.

const
  firstEffectTarget = 10 ## Those before are of the looks.
  levels = ord(high(EffectLevel)) + 1
  lookArea = area(32, 58, 576, 42)
  effectsArea = area(32, 108, 576, 326)
  (textWeight, buttonsWeight) = (5, 4)

func targetOf*(look: CrtLook): int = ord(look)

func targetOf*(effect: CrtEffect; level: EffectLevel): int =
  firstEffectTarget + ord(effect) * levels + ord(level)

func choose*(settings: var CrtSettings; number: int) =
  ## The player has clicked this target.
  if number < firstEffectTarget: settings.look = CrtLook.clicked(number)
  else:
    let place = number - firstEffectTarget
    settings.custom[CrtEffect.numbered(place div levels).get] =
      EffectLevel.numbered(place mod levels).get

func describe(effect: CrtEffect): string =
  case effect
  of scanlines: tr"Adds a grid of dark horizontal lines."
  of phosphorDots: tr"Adds a visible mesh of red, green and blue dots."
  of glow: tr"Lets bright things shine on what is around them."
  of monitorColors: tr"Makes colors darker and stronger."
  of highlights: tr"Makes the brightest colors stand out more."
  of softness: tr"Lets pixels run into each other a little."

func addRow(page: var Page; row: Area; name, explanation: string; buttons: seq[BarButton]) =
  ## The name of a choice, its explanation if it has one, and a button for each possibility.
  let columns = row.inside(margin).columns([textWeight, buttonsWeight])
  let lines = columns[0].rows(if explanation == "": 1 else: 2)
  page.writeLeft(lines[0], name, style(medium, softYellow))
  if explanation != "": page.writeLeft(lines[1], explanation, style(small, silver))
  page.addBar(columns[1], buttons)

func crtPage*(lettering: Lettering; game: Game; settings: CrtSettings; isSoftScreen: bool): Page =
  ## The effects of a look are always shown, but only those of the player's own can be changed.
  result = newPage(lettering)
  result.addTitle(tr"CRT Effects")
  result.addToday(game)
  result.addShade(lookArea)
  var looks: seq[BarButton]
  for look in CrtLook:
    looks.add tabButton(look.targetOf, @[look.trName], isShown = look == settings.look, small)
  result.addRow(lookArea, tr"Preset", "", looks)
  result.addShade(effectsArea)
  let rows = effectsArea.rows(ord(high(CrtEffect)) + 1)
  for effect, shown in settings.effects(isSoftScreen):
    var buttons: seq[BarButton]
    for level in EffectLevel:
      var button = tabButton(effect.targetOf(level), @[level.trName], isShown = level == shown,
                             small)
      if settings.look != customLook:
        button.number = none(int)
        if level != shown: button.color = lightGray
      buttons.add button
    result.addRow(rows[ord(effect)], effect.trName, effect.describe, buttons)
  result.addDone
  result.opening.start = some(settings.look.targetOf)
