## The first menu, and what is decided about a game before it begins.
##
## Needs nothing of the original.

import std/[deques, options, os, sequtils, strutils]
import helpers/[invented_worlds, own_games, suites]
import app/exchange
import io/[sealed_files, stored_values]
import sim/[games, random]
import sim/competitions/outcomes
import ui/[areas, controls, display, game_options, input_help, languages, lettering, letters, menus,
           page, page_parts]
import world/game_store
from helpers/folders import newFolder

# --- The first menu ---
# The first menu of the port, before there is any game and with no copy of the original.

from sim/random as luck import nil

const
  slot = 1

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
  folder.playWith(newAutosave(folder / "autosave"), luck.Random(state: 1997), prepare,
                  gameFolder = gameFolder)

proc playAdding(folder, source: string): Played =
  ## Hear that there are no files in a folder, put those of another one there, and begin a game.
  proc prepare(clicker: Clicker; world: World) =
    clicker.numbers = [startTargets[newGameItem], doneTarget].toDeque
    clicker.words = newGameNames.toDeque
    clicker.decide = proc (clicker: Clicker) =
      if fileExists(folder / "PLAYERS.DB1"): clicker.leave
      else:
        copyDir(source, folder)
        clicker.numbers = newGameClicks.toDeque
        clicker.click(clicker.numbers.popFirst)
  let saves = newFolder()
  saves.playWith(newAutosave(saves / "autosave"), luck.Random(state: 1997), prepare,
                 gameFolder = folder)

proc countEnters(most: int): int =
  ## Press Enter on the first menu, up to so many times: how often was it still there for that?
  let (saves, count) = (newFolder(), new int)
  proc prepare(clicker: Clicker; world: World) =
    clicker.decide = proc (clicker: Clicker) =
      if count[] == most: clicker.leave
      else:
        inc count[]
        clicker.press
  discard saves.playWith(newAutosave(saves / "autosave"), luck.Random(state: 1997), prepare,
                         gameFolder = inventedFolder)
  count[]

suite "the first menu of the port":
  test "leads out of the program":
    let start = newFolder().playFrom([], startTargets[restoreItem], doneTarget, doneTarget)
    check start.findPages("No saved games exist").len == 1

  test "stays there when Enter is pressed":
    check countEnters(most = 2) == 2

suite "without a copy of the game":
  test "all of the first menu can be opened, and a new game says what it needs":
    var clicks: seq[int]
    for item in [newGameItem, restoreItem, deleteItem, importDataItem, bestManagersItem,
                 importItem]:
      clicks.add @[startTargets[item], doneTarget]
    let start = playWithout(clicks).clicker
    check start.findPages("A new game needs a database").len == 1
    check start.findPages("Choose <Import Game Data>").len == 1
    check start.findPages("No saved games exist").len == 2

  test "files that the player adds meanwhile are found":
    let folder = newFolder()
    let game = folder.playAdding(inventedFolder)
    check game.clicker.findPages("A new game needs a database").len == 1
    check game.world.game.players.len > 0

# --- Options ---
# What is decided about a game before it begins.

const
  (wages, players) = (ord(payRisesOption), ord(playerCountOption))
  usualPlayers = 5000
  toOptions = startTargets[StartItem.choicesItem]
  look = [ord(optionsItem), ord(OptionsItem.choicesItem), ord(newGamesSection), doneTarget,
          doneTarget, ord(saveItem), yesTarget, doneTarget]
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
      check page.strokes.anyIt(it.kind == textStroke and it.text == speed.trName)

  test "are decided before it begins, shown in it, and saved with it":
    let folder = newFolder()
    let game = folder.play(newGameNames, @[toOptions, ord(newGamesSection), wages, players,
                                           doneTarget, doneTarget] &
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
    let later = folder.play([], @[toOptions, ord(newGamesSection), wages, doneTarget, doneTarget,
                                  startTargets[restoreItem], slot] &
                            @look)
    check later.world.game.choices == {}
    check newGameStore(folder).settings.choices == {fullBonuses}

type OldPreference {.pure.} = enum
  screenFades, crtLook ## The look of a CRT could only be on or off once.

suite "the preferences of a player":
  const
    fades = firstPickTarget + 1 ## on the page about photos, below the only collection

  test "change on the same pages before a game and in it, and stay for all games":
    let folder = newFolder()
    let first = folder.play(newGameNames, @[toOptions, ord(displaySection), ord(photosOption),
                                            fades, doneTarget, ord(skillsOption), doneTarget,
                                            ord(matchesSection), ord(speedOption), doneTarget,
                                            doneTarget] &
                                   @newGameClicks & @look)
    check first.display.settings.preferences == {screenFades, skillColors}
    check first.display.settings.matchSpeed == fastSpeed
    check first.world.game.choices == {}
    let second = folder.play([], @[startTargets[restoreItem], slot, ord(optionsItem),
                                   ord(OptionsItem.choicesItem), ord(displaySection),
                                   ord(photosOption), fades, doneTarget, doneTarget, doneTarget,
                                   ord(saveItem), yesTarget, doneTarget])
    check second.display.settings.preferences == {skillColors}
    check second.display.settings.matchSpeed == fastSpeed
    check newGameStore(folder).settings.preferences == {skillColors}

  test "tell the window at once how to look like a CRT, and also after the next start":
    let folder = newFolder()
    proc findEffects(clicks: varargs[int]): CrtEffects =
      ## When this was clicked, and then the window closed.
      let played = folder.playUntilClosed(newAutosave(folder / "autosave"), [], clicks,
                                          gameFolder = inventedFolder)
      played.clicker.exchange.readPage.crtEffects
    var own = classicEffects
    (own[glow], own[softness]) = (highEffect, noEffect)
    const way = [toOptions, ord(displaySection), ord(crtOption)]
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
                             OptionsView(canShowCrt: canShowCrt))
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
      window: some(WindowSettings(place: area(-1200, 40, 1280, 960), fillsScreen: true)))
    newGameStore(folder).keepSettings(settings)
    check newGameStore(folder).settings == settings
    check toSeq(walkFiles(folder / "*")).mapIt(it.extractFilename) == ["settings"]
    writeFile(folder / "settings", "nothing")
    let store = newGameStore(folder)
    check store.settings == Settings()
    check store.settings.crt.effects(isSoftScreen = false) == classicEffects

  test "are still there from the versions that had a file for each kind":
    let folder = newFolder()
    for (name, title, value) in [
        ("preferences", "preferences", toStored({OldPreference.screenFades, crtLook})),
        ("match-speed", "match speed", toStored(fastestSpeed)),
        ("crt-look", "look of a CRT", toStored(CrtSettings(look: noLook))),
        ("game-options", "game options", toStored({fullBonuses}))]:
      writeFile(folder / name, seal(value, "ChampyToo " & title & "\n", version = 1))
    writeFile(folder / "photo-collection", "Mine")
    let before = newGameStore(folder)
    check before.settings == Settings(preferences: {screenFades}, matchSpeed: fastestSpeed,
                                      crt: CrtSettings(look: noLook), photos: "Mine",
                                      choices: {fullBonuses})
    before.keepSettings(Settings()) # from now on only the new file counts
    check newGameStore(folder).settings == Settings()

suite "the pages of the options":
  let lettering = readGameFonts().measure
  test "have room for all options, whatever is chosen and can be":
    for isOn in [false, true]:
      let view = OptionsView(
        settings: Settings(preferences: if isOn: {Preference.low .. Preference.high} else: {}),
        choices: if isOn: {fullBonuses, allPlayers} else: {}, isInGame: isOn,
        sounds: if isOn: soundPreferences else: {}, canShowCrt: isOn, canLeaveScreen: isOn)
      for section in [newGamesSection, matchesSection, displaySection]:
        lettering.optionsPage(Game(), section, view).refuseRepeats # or it raises an error itself

  test "let nobody leave the full screen where there is no window":
    for canLeaveScreen in [true, false]:
      let page = lettering.optionsPage(Game(), displaySection,
                                       OptionsView(canLeaveScreen: canLeaveScreen))
      check page.targets.anyIt(it.number == ord(screenOption)) == canLeaveScreen

  test "have a switch that fills the screen":
    let folder = newFolder()
    let clicker = folder.playUntilClosed(newAutosave(""), [],
      [toOptions, ord(displaySection), ord(screenOption)], gameFolder = inventedFolder).clicker
    check clicker.exchange.takeScreenWish == some(true)
    check clicker.exchange.takeScreenWish.isNone # as the window has heard of it now
    check clicker.exchange.readWindow.fillsScreen
    check clicker.texts[^1].count("On") > clicker.texts[^2].count("On")

  test "show it when the player fills the screen with a key":
    proc prepare(clicker: Clicker; world: World) =
      clicker.numbers = [toOptions, ord(displaySection)].toDeque
      clicker.decide = proc (clicker: Clicker) =
        if clicker.exchange.readWindow.fillsScreen: clicker.leave
        else: clicker.exchange.tell(WindowState(fillsScreen: true))
    let clicker = newFolder().playWith(newAutosave(""), luck.Random(state: 1997), prepare,
                                       gameFolder = inventedFolder).clicker
    check clicker.texts[^1].count("On") > clicker.texts[^2].count("On")

suite "the page about the controls":
  let lettering = readGameFonts().measure
  func says(page: Page; text: string): bool =
    page.strokes.anyIt(it.kind == textStroke and it.text == text)

  test "has all of its texts as a whole for every device":
    for device in InputDevice:
      for controller in ControllerKind:
        let page = lettering.inputHelpPage(InputHelp(device: device, controller: controller))
        for stroke in page.strokes: # A text without room ends with a dot, and no row has one.
          if stroke.kind == textStroke and stroke.size == medium:
            check not stroke.text.endsWith(".")
        check page.targets.len == 4 # three devices, and Done

  test "calls the buttons of a controller what they are called there":
    for (controller, action, back) in [(xboxController, "A", "B"), (nintendoController, "B", "A"),
                                       (playStationController, "Cross", "Circle"),
                                       (otherController, "Lower button", "Right button")]:
      let page = lettering.inputHelpPage(InputHelp(device: controllerDevice,
                                                   controller: controller))
      check page.says(action) and page.says(back)

  test "begins with what the player uses":
    let folder = newFolder()
    proc prepare(clicker: Clicker; world: World) =
      clicker.exchange.tell(WindowState(device: controllerDevice, controller: nintendoController))
      clicker.numbers = [toOptions, ord(controlsSection), ord(keyboardDevice)].toDeque
      clicker.leaves = true
    let clicker = folder.playWith(newAutosave(""), luck.Random(state: 1997), prepare,
                                  gameFolder = inventedFolder).clicker
    check clicker.findPages("Minus and Plus").len == 1
    check clicker.findPages("Pictures are saved in").len > 0
