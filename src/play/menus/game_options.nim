## The game options: what the player can decide about games and about the program, how the game is
## controlled, and the data that were imported.

import std/[options, sequtils, setutils, strutils, times]
import ../../io/texts
import ../../sim/games
import ../../ui/[controls, display, input_help, page_parts]
import ../../ui/game_options as option_pages
import ../../world/game_store
import data_import, menus

const glance = initDuration(milliseconds = 250)
  ## Within this time a page shows that the player has changed the window by other means.

proc chooseCrtLook(display: Display; game: Game) =
  ## Let the player choose how the picture looks. It changes with each click.
  display.visit:
    while true:
      display.show(crtPage(display.lettering, game, display.settings.crt, display.isSoftScreen))
      let number = display.ask
      if number == doneTarget: break
      display.settings.crt.choose(number)

proc choosePhotos(display: Display; store: GameStore) =
  ## Let the player choose the photos behind the pages, and see them at once.
  template preferences: untyped = display.settings.preferences
  display.visit:
    while true:
      let photos = store.library.listPhotos
      let current = store.findPhotos
      let row = display.pick(photosView(photos.mapIt(it.name),
                                        photos.filterIt(it.folder == current).mapIt(it.name).join,
                                        fades = screenFades in preferences))
      if row.isNone: break
      if row.get == photos.len: preferences[screenFades] = screenFades notin preferences
      else:
        display.settings.photos = photos[row.get].name
        store.keepSettings(display.settings)
        display.usePhotos(photos[row.get].folder)

proc change(display: Display; store: GameStore; game: Game; option: GameOption;
            sounds: set[Preference]) =
  ## Do what a click on the button of an option does.
  template settings: untyped = display.settings
  template switch(all, one: untyped) = all[one] = one notin all
  case option
  of payRisesOption: switch(settings.choices, fullBonuses)
  of playerCountOption: switch(settings.choices, allPlayers)
  of speedOption: settings.matchSpeed = settings.matchSpeed.next
  of crowdOption: settings.preferences.change(crowdSounds, sounds)
  of commentsOption: settings.preferences.change(spokenComments, sounds)
  of screenOption: display.fillScreen(not display.window.fillsScreen)
  of photosOption: display.choosePhotos(store)
  of crtOption: display.chooseCrtLook(game)
  of skillsOption: settings.preferences.change(skillColors, sounds)

proc showSection(display: Display; store: GameStore; game: Game; section: OptionsSection;
                 isInGame: bool) =
  ## Show the options of a section, and change them, until the player leaves the page.
  let sounds = store.findSounds
  while true:
    let view = OptionsView(settings: display.settings, isInGame: isInGame, sounds: sounds,
                           choices: if isInGame: game.choices else: display.settings.choices,
                           canShowCrt: display.canShowCrt, canLeaveScreen: display.canLeaveScreen,
                           fillsScreen: display.window.fillsScreen)
    display.show(optionsPage(display.lettering, game, section, view))
    var number = none(int)
    while number.isNone and display.window.fillsScreen == view.fillsScreen:
      number = display.askFor(some(glance))
    if number == some(doneTarget): return
    if number.isSome: display.change(store, game, GameOption.clicked(number.get), sounds)

proc showControls(display: Display) =
  ## Tell how the game is controlled, first with what the player holds in their hands.
  var help = InputHelp(device: display.window.device, controller: display.window.controller,
                       isMac: defined(macosx), pictureFolder: display.pictureFolder.readable)
  while true:
    display.show(inputHelpPage(display.lettering, help))
    let number = display.ask
    if number == doneTarget: return
    help.device = InputDevice.clicked(number)

proc showGameOptions*(display: Display; store: GameStore; game = none(Game);
                      importMore: proc () {.gcsafe.} = nil) =
  ## Let the player decide how the program is to be, and how the next new game is, or see what was
  ## decided about the `game` that they play. More data can only be imported before there is one.
  let shown = game.get(Game())
  display.visit:
    while true:
      display.show(menuPage(display.lettering, shown, gameOptionsMenu(isInGame = game.isSome)))
      let number = display.ask
      if number == doneTarget: break
      let section = OptionsSection.clicked(number)
      display.visit:
        case section
        of newGamesSection, matchesSection, displaySection:
          display.showSection(store, shown, section, isInGame = game.isSome)
        of controlsSection: display.showControls
        of dataSection: display.showImported(store, importMore)
      store.keepSettings(display.settings)
