## The game options: what the player can decide about games and about the program, how the game is
## controlled, and the data that were imported.

import std/[options, sequtils, setutils, times]
import ../../sim/games
import ../../ui/[controls, display, input_help, languages, page_parts]
import ../../ui/game_options as option_pages
import ../../world/game_store
import data_import, menus

const glance = initDuration(milliseconds = 250)
  ## Within this time a page shows that the player has changed the window by other means.

proc chooseCrtLook(display: Display; game: Game) =
  ## Let the player choose how the picture looks. It changes with each click.
  display.visit:
    while true:
      display.show(crtPage(display.lettering, game, display.settings.crt,
                           display.window.isSoftScreen))
      let number = display.ask
      if number == doneTarget: break
      display.settings.crt.choose(number)

proc choosePhotos(display: Display; store: GameStore) =
  ## Let the player choose the photos behind the pages, and see them at once.
  template preferences: untyped = display.settings.preferences
  let photos = store.library.list(photoData)
  display.visit:
    while true:
      let row = display.pick(photosView(photos.map(shownName), store.findPhotos.shownName,
                                        fades = screenFades in preferences))
      if row.isNone: break
      if row.get == photos.len: preferences.toggle {screenFades}
      else:
        display.settings.photos = photos[row.get].name
        store.keepSettings(display.settings)
        store.lookAgain

proc chooseComments(display: Display; store: GameStore) =
  ## Let the player choose what is written during the next matches. What is spoken goes with it.
  let comments = store.library.list(commentData)
  display.visit:
    while true:
      let row = display.pick(commentsView(comments.map(shownName), store.findComments.shownName))
      if row.isNone: break
      display.settings.comments = comments[row.get].name
      store.keepSettings(display.settings)
      store.lookAgain

proc change(display: Display; store: GameStore; game: Game; option: GameOption;
            sounds: FoundSounds) =
  ## Do what a click on the button of an option does.
  template settings: untyped = display.settings
  let step = display.stepOfClick
  case option
  of payRisesOption: settings.choices.toggle {fullBonuses}
  of playerCountOption: settings.choices.toggle {allPlayers}
  of speedOption: settings.matchSpeed = settings.matchSpeed.turned(step)
  of crowdOption: settings.preferences.toggle {crowdSounds}
  of commentsOption: display.chooseComments(store)
  of speechOption:
    settings.commentary = settings.commentary.turned(step, sounds.commentaries)
  of screenOption: display.fillScreen(not display.window.fillsScreen)
  of ambientOption: settings.preferences.toggle {blackBars}
  of photosOption: display.choosePhotos(store)
  of crtOption: display.chooseCrtLook(game)
  of skillsOption: settings.skillScale = settings.skillScale.turned(step)
  of countriesOption: settings.preferences.toggle {quietCountries}

proc showOptions(display: Display; store: GameStore; game: Game; section: OptionsSection;
                 isInGame: bool): int =
  ## Show the options of a section, and change them, until the player presses `Done` or a tab. What
  ## comes of it is the number of that.
  result = doneTarget
  var sounds = store.findSounds
  while true:
    let view = OptionsView(settings: display.settings, isInGame: isInGame, sounds: sounds,
                           choices: if isInGame: game.choices else: display.settings.choices,
                           photos: store.findPhotos.shownName,
                           comments: store.findComments.shownName,
                           window: display.window)
    display.show(optionsPage(display.lettering, game, section, view))
    var number = none(int)
    while number.isNone and display.window.fillsScreen == view.window.fillsScreen:
      number = display.askFor(some(glance))
    if number.isNone: continue
    if number.get == doneTarget or number.get.sectionOf.isSome: return number.get
    let option = GameOption.clicked(number.get)
    display.change(store, game, option, sounds)
    if option == commentsOption: sounds = store.findSounds # They follow its language.

proc changeTouch(display: Display) =
  ## Turn touch input on or off. Who taps on `Off` could never tap on it again, so they are asked.
  let step = display.stepOfClick
  let touch = display.settings.touch.turned(step)
  if touch == neverTouch and display.window.device == touchDevice and
      not display.confirm(Message(heading: optionsTitle(), title: tr"Touch Input Off",
        text: tr("You can only turn it on again with a controller, a mouse or a keyboard. Turn " &
                 "it off ?"))):
    display.settings.touch = touch.turned(step)
  else: display.settings.touch = touch

proc showControls(display: Display; sections: Sections): int =
  ## Tell how the game is controlled, first with what the player holds in their hands, in the same
  ## way.
  var help = InputHelp(device: display.window.device, isMac: defined(macosx))
  while true:
    (help.controller, help.touch) = (display.controllerLayout, display.settings.touch)
    display.show(inputHelpPage(display.lettering, optionsTitle(), sections, help))
    result = display.ask
    if result == doneTarget or sections.has(result): return
    case result
    of swapTarget: display.settings.preferences.toggle {swappedButtons}
    of touchTarget: display.changeTouch
    else: help.device = InputDevice.clicked(result)

proc showGameOptions*(display: Display; store: GameStore; game: Game; isInGame: bool;
                      importMore: proc () {.gcsafe.} = nil) =
  ## Let the player decide how the program is to be, and how the next new game is, or see what was
  ## decided about the one that they play. Then they begin with what they can change. More data can
  ## only be imported before there is a game.
  var section = some(if isInGame: matchesSection else: newGamesSection)
  display.visit:
    while section.isSome:
      let sections = section.get.optionsSections(isInGame)
      let number = case section.get
        of newGamesSection, matchesSection, newsSection, displaySection:
          display.showOptions(store, game, section.get, isInGame)
        of controlsSection: display.showControls(sections)
        of dataSection: display.showImported(store, optionsTitle(), sections, importMore)
      store.keepSettings(display.settings)
      section = number.sectionOf
