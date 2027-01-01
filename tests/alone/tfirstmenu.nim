## The first menu, and what is decided about a game before it begins.

import std/[deques, options, os, sequtils]
from std/strutils import contains, endsWith, join, startsWith
import helpers/[invented_worlds, own_games, suites]
import app/[clickables, exchange, navigation, player_input]
from app/sdl import version
import sim/[games, random]
import sim/competitions/outcomes
import sim/transfers/search
from sim/clubs import directStyle
from sim/teams/lineups import TacticsPreset
import ui/[areas, controls, credits, display, game_options, input_help, languages, lettering,
           list_pages, menus, messages, notices, page, page_parts]
import world/game_store
from helpers/folders import newFolder
from helpers/roaming import findLost

const slot = 1

func says(page: Page; text: string): bool =
  page.strokes.anyIt(it.kind == textStroke and it.text == text)

# --- The first menu ---
# It also has to do without a copy of the original.

proc playFrom(folder: string; words: openArray[string]; clicks: varargs[int]): Clicker =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder).clicker

proc playWithout(clicks: seq[int]; words: seq[string] = @[];
                 gameFolder = newFolder() / "no-game"): Played =
  ## Click all this without a copy of the game.
  let folder = newFolder()
  proc prepare(clicker: Clicker; world: World) =
    (clicker.numbers, clicker.words) = (clicks.toDeque, words.toDeque)
    clicker.leaves = true
  folder.playWith(newAutosave(folder / "autosave"), Random(state: 1997), prepare,
                  gameFolder = gameFolder)

proc playAdding(source: string): Played =
  ## Hear that there is no database, put one where the program keeps them, and begin a game.
  let saves = newFolder()
  let database = saves / "data" / "databases" / "Mine"
  proc prepare(clicker: Clicker; world: World) =
    clicker.numbers = [startTargets[newGameItem], noTarget].toDeque
    clicker.words = newGameNames.toDeque
    clicker.decide = proc (clicker: Clicker) =
      if dirExists(database): clicker.leave
      else:
        copyDir(source, database)
        clicker.numbers = newGameClicks.toDeque
        clicker.click(clicker.numbers.popFirst)
  saves.playWith(newAutosave(saves / "autosave"), Random(state: 1997), prepare, gameFolder = "")

proc countEnters(most: int): int =
  ## Press Enter on the first menu, up to so many times: how often was it still there for that?
  let (saves, count) = (newFolder(), new int)
  proc prepare(clicker: Clicker; world: World) =
    clicker.decide = proc (clicker: Clicker) =
      if count[] == most: clicker.leave
      else:
        inc count[]
        clicker.press
  discard saves.playWith(newAutosave(saves / "autosave"), Random(state: 1997), prepare,
                         gameFolder = inventedFolder)
  count[]

suite "the first menu of ChampyToo":
  test "leads out of the program":
    let start = newFolder().playFrom([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1

  test "stays there when Enter is pressed":
    check countEnters(most = 2) == 2

  test "says which version of ChampyToo it is, and the original's says which that was":
    let start = newFolder().playFrom([], doneTarget)
    check start.findPages("ChampyToo " & version).len == 1
    check start.findPages("9798 v2.93 GBR").len == 0
    let original = startPage(readGameFonts().measure, {})
    check original.says("9798 v2.93 GBR")

  test "returns to the choice of leagues when none was chosen, with nothing lost":
    let folder = newFolder()
    let start = folder.playUntilClosed(newAutosave(folder / "autosave"), newGameNames,
      @[startTargets[newGameItem], doneTarget, doneTarget] & newGameClicks[1 .. ^1],
      gameFolder = inventedFolder)
    check start.clicker.findPages("must have at least one league").len == 1
    check start.world.game.humans.len == 1
    proc prepare(clicker: Clicker; world: World) =
      clicker.numbers = [startTargets[newGameItem], doneTarget, doneTarget, doneTarget].toDeque
    let original = newFolder().playWith(newAutosave(""), Random(state: 1), prepare,
                                        kept = {forgottenLeagues}, gameFolder = inventedFolder)
    check not original.wasClosed # as the last click was on `Quit Program`

  test "can be reached again from the choice of leagues":
    let folder = newFolder()
    let start = folder.playFrom([], startTargets[newGameItem], 1, escapeTarget, doneTarget)
    check start.findPages("Choose Leagues to Run").len == 2 # once with a league
    check start.findPages("Restore").len == 2
    check not fileExists(folder.saveOf(slot))

suite "the choice of the first team":
  test "can be cancelled, which leads to the first menu after a question":
    for (key, answer) in {escapeTarget: yesTarget, escape: yesTarget, stepBack: yesTarget}:
      let folder = newFolder()
      let start = folder.playFrom([""], newGameClicks[0 .. 3] & @[key, noTarget, key, answer,
                                                                  doneTarget])
      check start.findPages("Quit without saving").len == 2
      check start.findPages("Restore").len == 2 # the first menu, before and after
      check not fileExists(folder.saveOf(slot))

suite "the credits":
  func texts(page: Page): string =
    page.strokes.filterIt(it.kind == textStroke).mapIt(it.text).deduplicate(
      isSorted = true).join(" ") # each is drawn twice, as it has a shadow

  proc show(shown: int; version = ""): string =
    creditsPage(readGameFonts().measure, Game(), gameName, shown, version).texts

  test "begin with ChampyToo, and then are the original's":
    let own = show(1, version)
    for words in ["version " & version, "GNU General Public License",
                  "https://github.com/champytoo/champytoo"]: check words in own
    check countCreditsPages(version) == countCreditsPages("") + 1
    for page in 2 .. countCreditsPages(""): # The first one has a way back now.
      check show(page + 1, version) == show(page)

suite "without a copy of the game":
  test "all of the first menu can be opened, and a new game says what it needs":
    var clicks: seq[int]
    for item in [newGameItem, restoreItem, deleteItem, importDataItem, bestManagersItem,
                 importItem]:
      clicks.add @[startTargets[item], if item == newGameItem: noTarget else: doneTarget]
    let start = playWithout(clicks).clicker
    check start.findPages("A new game needs a database").len == 1
    check start.findPages("TMDATA.DB1, PLAYERS.DB1 and MGDATA.DB1").len == 1
    check start.findPages("No saved games exist").len == 2
    check start.findPages("There is no database yet.").len == 1

  test "a new game leads to the import, and goes on from there":
    let start = playWithout(@[startTargets[newGameItem], yesTarget, cornerTarget, actionTarget,
                              yesTarget, doneTarget] & newGameClicks[1 .. ^1],
                            @[inventedFolder, "", ""] & @newGameNames)
    check start.clicker.findPages("Import them now ?").len == 1
    check start.clicker.findPages("New games can use the database").len == 1
    check start.world.game.humans.len == 1

  test "a new game begins nothing if nothing was imported":
    let start = playWithout(@[startTargets[newGameItem], yesTarget, doneTarget, doneTarget])
    check start.clicker.findPages("Choose Leagues to Run").len == 0

  test "the import is selected first, and a new game once there is something":
    let lettering = readGameFonts().measure
    let (without, with) = (startPage(lettering, {importDataItem}, lacksDatabase = true),
                           startPage(lettering, {importDataItem}))
    check without.opening.start == some(startTargets[importDataItem])
    check with.opening.start == some(startTargets[newGameItem])
    check with.opening.screen != without.opening.screen

  test "files that the player adds meanwhile are found":
    let game = playAdding(inventedFolder)
    check game.clicker.findPages("A new game needs a database").len == 1
    check game.world.game.players.len > 0

# --- Options ---

const
  (wages, players) = (ord(payRisesOption), ord(playerCountOption))
  usualPlayers = 5000
  toOptions = startTargets[StartItem.choicesItem]
  look = [ord(optionsItem), ord(OptionsItem.choicesItem), newGamesSection.targetOf, doneTarget,
          ord(saveItem), yesTarget, doneTarget]
  (premierStandard, full, least) = (16, 4000.0, 100.0) ## rounded, as all wages are

proc play(folder: string; words: openArray[string]; clicks: seq[int]): Played =
  folder.playUntilClosed(newAutosave(folder / "autosave"), words, clicks, leaves = false,
                         gameFolder = inventedFolder, skipsNews = true)

func raised(choices: set[GameChoice]; wage: float): float =
  ## By how much a title raises the wage of a player whose contract promises that.
  let (club, division, player) = (ClubId(0), CompetitionId(0), PlayerId(0))
  var game = Game(choices: choices)
  var random = Random(state: 1)
  game.today = some(Date(year: 1998, month: 5, day: 10))
  game.competitions.add Competition(standard: premierStandard, importance: 1)
  game.clubs.add Club(squadSize: 1)
  game.clubs[club].squad[0] = some(player)
  game.players.add Player(wage: wage, bonuses: {domesticTrophyBonus},
                          born: Date(year: 1970, month: 1, day: 1))
  discard game.succeed(club, division, title, random)
  game.players[player].wage - wage

suite "the rises of wages after a success":
  test "are the least there is, as in the original, if nobody wants them otherwise":
    check raised({}, 10_000) == least
    check raised({}, 10) == least

  test "follow the standard of the competition, but not beyond three times the wage":
    check raised({fullBonuses}, 10_000) == full
    check raised({fullBonuses}, 1_000) == 3_000
    check raised({fullBonuses}, 10) == least

suite "the options of a game":
  test "show each match speed as a whole":
    let lettering = readGameFonts().measure
    for speed in MatchSpeed:
      let page = lettering.optionsPage(Game(), matchesSection,
                                       OptionsView(settings: Settings(matchSpeed: speed)))
      check page.says(speed.trName)

  test "are decided before it begins, shown in it, and saved with it":
    let folder = newFolder()
    let game = folder.play(newGameNames, @[toOptions, wages, players, doneTarget] &
                                         @newGameClicks & @look)
    check game.clicker.findPages("This is for new games").len == 3 # before and after each click
    check game.clicker.findPages("decided before the game began").len == 1
    check game.world.game.choices == {fullBonuses, allPlayers}
    check game.world.game.players.len > usualPlayers
    check restore(folder.saveOf(slot)).game.choices == {fullBonuses, allPlayers}

  test "are as in the original at first":
    let game = newFolder().play(newGameNames, @newGameClicks & @look)
    check game.world.game.choices == {}
    check game.world.game.players.len == usualPlayers

  test "stay for the next new game, but do not change one that was begun":
    let folder = newFolder()
    discard folder.play(newGameNames, @newGameClicks & @look)
    let later = folder.play([], @[toOptions, wages, doneTarget,
                                  startTargets[restoreItem], slot] &
                            @look)
    check later.world.game.choices == {}
    check newGameStore(folder).settings.choices == {fullBonuses}

suite "the preferences of a player":
  const
    fades = firstPickTarget + 1 ## on the page about photos, below the only collection

  test "change on the same pages before a game and in it, and stay for all games":
    let folder = newFolder()
    check newGameStore(folder).settings == Settings()
    let first = folder.play(newGameNames, @[toOptions, displaySection.targetOf, ord(photosOption),
                                            fades, doneTarget, ord(skillsOption),
                                            ord(skillsOption),
                                            matchesSection.targetOf, ord(speedOption),
                                            newsSection.targetOf, ord(countriesOption),
                                            doneTarget] &
                                   @newGameClicks & @look)
    check first.display.settings.preferences == {screenFades, quietCountries}
    check first.display.settings.skillScale == noScale
    check first.display.settings.matchSpeed == fastSpeed
    check first.world.game.choices == {}
    let second = folder.play([], @[startTargets[restoreItem], slot, ord(optionsItem),
                                   ord(OptionsItem.choicesItem), displaySection.targetOf,
                                   ord(photosOption), fades, doneTarget,
                                   newsSection.targetOf, ord(countriesOption), doneTarget,
                                   ord(saveItem), yesTarget, doneTarget])
    check second.display.settings.preferences == {}
    check second.display.settings.skillScale == noScale
    check second.display.settings.matchSpeed == fastSpeed
    check newGameStore(folder).settings.preferences == {}

  test "that have more than two choices go on to the next one":
    proc choose(section: OptionsSection; option: GameOption; count: int): Settings =
      let folder = newFolder()
      let clicks = @[toOptions, section.targetOf] & ord(option).repeat(count)
      discard folder.playUntilClosed(newAutosave(""), [], clicks & doneTarget,
                                     gameFolder = inventedFolder)
      newGameStore(folder).settings
    for count, scale in [redToGreen, redToCyan, noScale, redToGreen]:
      check choose(displaySection, skillsOption, count).skillScale == scale
    check choose(matchesSection, speedOption, count = 3).matchSpeed == fastestSpeed

  test "tell the window at once how to look like a CRT, and also after the next start":
    let folder = newFolder()
    proc findEffects(clicks: varargs[int]): CrtEffects =
      ## When this was clicked, and then the window closed.
      let played = folder.playUntilClosed(newAutosave(folder / "autosave"), [], clicks,
                                          gameFolder = inventedFolder)
      played.clicker.exchange.readPage.wishes.crtEffects
    var own = classicEffects
    (own[glow], own[softness]) = (highEffect, noEffect)
    const way = [toOptions, displaySection.targetOf, ord(crtOption)]
    check findEffects(toOptions) == classicEffects
    check findEffects(@way & noLook.targetOf) == noEffects
    check findEffects(toOptions) == noEffects
    check findEffects(@way & @[customLook.targetOf, glow.targetOf(highEffect),
                               softness.targetOf(noEffect), doneTarget]) == own
    check findEffects(@way & classicLook.targetOf) == classicEffects
    check findEffects(@way & customLook.targetOf) == own

  test "make nothing softer in the classic look of a CRT if the screen does that already":
    for look in CrtLook:
      let settings = CrtSettings(look: look)
      var expected = settings.effects(isSoftScreen = false)
      if look == classicLook: expected[softness] = noEffect
      check settings.effects(isSoftScreen = true) == expected

  test "do not offer to look like a CRT if the graphics card cannot do it":
    let lettering = readGameFonts().measure
    for canShowCrt in [true, false]:
      let page = optionsPage(lettering, Game(), displaySection,
                             OptionsView(window: WindowState(canShowCrt: canShowCrt)))
      check page.targets.anyIt(it.number == ord(crtOption)) == canShowCrt

  test "only let the effects of the player's own look of a CRT be changed":
    let lettering = readGameFonts().measure
    for look in CrtLook:
      let page = crtPage(lettering, Game(), CrtSettings(look: look), isSoftScreen = false)
      let numbers = page.targets.mapIt(it.number)
      check (softness.targetOf(highEffect) in numbers) == (look == customLook)

  test "are all in one file, and as usual if that is damaged":
    let folder = newFolder()
    let settings = Settings(
      preferences: {screenFades}, matchSpeed: fastestSpeed, crt: CrtSettings(look: noLook),
      photos: "Mine", choices: {fullBonuses},
      presets: @[SearchPreset(name: "Young", criteria: usualCriteria(basedAtHome))],
      tactics: @[TacticsPreset(name: "Narrow", style: directStyle)],
      window: some(WindowSettings(place: area(-1200, 40, 1280, 960), fillsScreen: true)))
    newGameStore(folder).keepSettings(settings)
    check newGameStore(folder).settings == settings
    check toSeq(walkFiles(folder / "*")).mapIt(it.extractFilename) == ["settings"]
    writeFile(folder / "settings", "nothing")
    let store = newGameStore(folder)
    check store.settings == Settings()
    check store.settings.crt.effects(isSoftScreen = false) == classicEffects

suite "the pages of the options":
  const allSounds = FoundSounds(hasCrowd: true,
                                commentaries: {Commentary.low .. Commentary.high})
  let lettering = readGameFonts().measure
  test "have room for all options, whatever is chosen and can be":
    for isOn in [false, true]:
      let view = OptionsView(
        settings: Settings(
          preferences: if isOn: {Preference.low .. Preference.high} else: {},
          skillScale: if isOn: high(SkillScale) else: noScale,
          commentary: if isOn: high(Commentary) else: noCommentary),
        choices: if isOn: {fullBonuses, allPlayers} else: {}, isInGame: isOn,
        sounds: if isOn: allSounds else: FoundSounds(),
        window: WindowState(canShowCrt: isOn, canLeaveScreen: isOn))
      for section in [newGamesSection, matchesSection, displaySection]:
        lettering.optionsPage(Game(), section, view).refuseRepeats # or it raises an error itself

  test "name the photos and the commentary, or have a gray button if there are none":
    let longName = strutils.repeat('W', 30) # with the most letters
    for (section, option, name, none) in [
        (displaySection, photosOption, "Background photos", "None"),
        (matchesSection, commentsOption, "Written commentary", "ChampyToo")]:
      for used in ["", "Official 97/98 French", longName]:
        let page = lettering.optionsPage(Game(), section, OptionsView(photos: used, comments: used))
        let texts = page.strokes.filterIt(it.kind == textStroke).mapIt(it.text)
        check page.targets.anyIt(it.number == ord(option)) == (used != "")
        check name in texts
        if used != longName: check (if used == "": none else: used) in texts
        else: check texts.anyIt(it.startsWith("WWW") and it.endsWith("."))

  test "let nobody leave the full screen where there is no window":
    for canLeaveScreen in [true, false]:
      let page = lettering.optionsPage(
        Game(), displaySection, OptionsView(window: WindowState(canLeaveScreen: canLeaveScreen)))
      check page.targets.anyIt(it.number == ord(screenOption)) == canLeaveScreen

  test "have a switch that fills the screen":
    let folder = newFolder()
    let clicker = folder.playUntilClosed(newAutosave(""), [],
      [toOptions, displaySection.targetOf, ord(screenOption)], gameFolder = inventedFolder).clicker
    check clicker.exchange.takeScreenWish == some(true)
    check clicker.exchange.takeScreenWish.isNone # as the window has heard of it now
    check clicker.exchange.readWindow.fillsScreen
    check clicker.texts[^1].count("On") > clicker.texts[^2].count("On")

  test "show it when the player fills the screen with a key":
    proc prepare(clicker: Clicker; world: World) =
      clicker.numbers = [toOptions, displaySection.targetOf].toDeque
      clicker.decide = proc (clicker: Clicker) =
        if clicker.exchange.readWindow.fillsScreen: clicker.leave
        else: clicker.exchange.tell(WindowState(fillsScreen: true))
    let clicker = newFolder().playWith(newAutosave(""), Random(state: 1997), prepare,
                                       gameFolder = inventedFolder).clicker
    check clicker.texts[^1].count("On") > clicker.texts[^2].count("On")

suite "the page about the controls":
  let lettering = readGameFonts().measure
  func helpPage(lettering: Lettering; help: InputHelp): Page =
    lettering.inputHelpPage("Game Options", controlsSection.optionsSections(isInGame = true), help)

  test "has all of its texts as a whole for every device":
    for device in InputDevice:
      for controller in ControllerKind:
        let layout = ControllerLayout(kind: controller, isSwapped: true)
        let page = lettering.helpPage(InputHelp(device: device, controller: layout))
        for stroke in page.strokes: # A text without room ends with a dot, and no row has one.
          if stroke.kind == textStroke and stroke.size == medium:
            check not stroke.text.endsWith(".")
        var others = [doneTarget].toSeq
        if device == controllerDevice: others.add swapTarget
        if device == touchDevice: others.add touchTarget
        check page.targets.len == InputDevice.toSeq.len + OptionsSection.toSeq.len + others.len

  test "gives the names of keys a color of their own":
    let page = lettering.helpPage(InputHelp(device: keyboardDevice))
    for (text, color) in {"Alt": softYellow, " on Done": white}:
      check page.strokes.anyIt(it.kind == textStroke and it.text == text and it.color == color)

  test "calls the buttons of a controller what they are called there":
    for (kind, action, back) in [(xboxController, "A", "B"), (nintendoController, "B", "A"),
                                 (playStationController, "Cross", "Circle"),
                                 (otherController, "A", "B")]:
      for isSwapped in [false, true]:
        let layout = ControllerLayout(kind: kind, isSwapped: isSwapped)
        check layout.nameOf(lowerButton) == (if isSwapped: back else: action)
        check layout.nameOf(rightHandButton) == (if isSwapped: action else: back)
        let page = lettering.helpPage(InputHelp(device: controllerDevice, controller: layout))
        check page.says(action) and page.says(back)

  test "lets a controller go through the tabs at the top, and not through the devices":
    for device in InputDevice:
      let page = lettering.helpPage(InputHelp(device: device))
      check page.opening.turns == [some(displaySection.targetOf), some(dataSection.targetOf)]

  test "lets a controller turn the pages of a list, unless there are tabs at the top":
    var view = PickView(pages: Pages(shown: 2, count: 3))
    proc turns(): Steps = lettering.pickPage(view).opening.turns
    check turns() == [some(list_pages.previousTarget), some(list_pages.nextTarget)]
    view.sections = dataSection.optionsSections(isInGame = false)
    check turns() == [some(controlsSection.targetOf), some(OptionsSection.low.targetOf)]

  test "leads from each row of a list to the button beside it, and back":
    var view = PickView(rowButton: "Copy", pages: Pages(shown: 1, count: 1))
    for number in 1 .. rowsPerPage: view.rows.add PickRow(name: $number)
    var clickables = Clickables()
    for target in lettering.pickPage(view).targets: clickables.add target
    let controls = clickables.listControls(OpenPages.default)
    proc find(number: int): Control = controls.filterIt(it.number == number)[0]
    for line in 0 ..< rowsPerPage:
      let (row, button) = (find(firstPickTarget + line), find(firstRowButtonTarget + line))
      check controls.findNext(row, toRight) == some(button)
      check controls.findNext(button, toLeft) == some(row)
    check ShownPage(controls: controls).findLost.len == 0

  test "swaps the buttons of a controller for now and for later":
    let folder = newFolder()
    let clicks = [toOptions, controlsSection.targetOf, ord(controllerDevice), swapTarget]
    for isSwapped in [true, false]:
      let clicker = folder.playUntilClosed(newAutosave(""), [], clicks,
                                           gameFolder = inventedFolder).clicker
      check clicker.exchange.readPage.wishes.swapsButtons == isSwapped
      check (swappedButtons in newGameStore(folder).settings.preferences) == isSwapped

  test "lets the player choose when a touch counts, but asks before a finger turns it off":
    const toTouch = @[toOptions, controlsSection.targetOf, ord(touchDevice)]
    proc choose(device: InputDevice; clicks: varargs[int]): (TouchInput, int) =
      let folder = newFolder()
      let all = toTouch & @clicks & doneTarget
      proc prepare(clicker: Clicker; world: World) =
        clicker.exchange.tell(WindowState(device: device))
        clicker.numbers = all.toDeque
        clicker.leaves = true
      let clicker = folder.playWith(newAutosave(""), Random(state: 1997), prepare,
                                    gameFolder = inventedFolder).clicker
      (newGameStore(folder).settings.touch, clicker.findPages("You can only turn it on again").len)
    check Settings().touch == touchWithoutController
    check choose(controllerDevice, touchTarget) == (alwaysTouch, 0)
    check choose(controllerDevice, touchTarget, touchTarget) == (neverTouch, 0)
    check choose(touchDevice, touchTarget, touchTarget, yesTarget) == (neverTouch, 1)
    check choose(touchDevice, touchTarget, touchTarget, noTarget) == (touchWithoutController, 1)

  test "begins with what the player uses":
    let folder = newFolder()
    proc prepare(clicker: Clicker; world: World) =
      clicker.exchange.tell(WindowState(device: controllerDevice, controller: nintendoController))
      clicker.numbers = [toOptions, controlsSection.targetOf, ord(keyboardDevice)].toDeque
      clicker.leaves = true
    let clicker = folder.playWith(newAutosave(""), Random(state: 1997), prepare,
                                  gameFolder = inventedFolder).clicker
    check clicker.findPages("Minus").len == 1
    check clicker.findPages("Take a screenshot").len > 0
