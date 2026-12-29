## Saving, the credits and the fan club.

import ../../ui/[bars, credits, display, languages, main_menu, menu, notices]
import ../../world/[game_store, worlds]
import ../doors
import game_options, menus

const fanClubSite = "http://www.techcities.co.uk"

func describeFanClub(): string =
  tr("The Sports Interactive team are delighted to support this long-awaited fan club which has " &
     "been set up by Marc Duffy (Doubli) and J.S Foo (Plastiqe), who have followed the game " &
     "since its very release back in 1992. Everything you need to know about the fan-club can be " &
     "found at the Techcities UK Official Championship Manager Fan Club :") & " > >" & fanClubSite

proc saveAndOffer(menus: Menus) =
  ## Save the game, and ask whether that was all for today.
  menus.save(isSilent = false)
  if menus.display.confirm(Message(heading: gameName, title: tr"Quit Game", isLine: true,
                                   text: tr"Quit and return to DOS/Windows ?")):
    menus.doors.leave()

proc showCredits(display: Display; game: Game) =
  ## Let the player read who made the game.
  var shown = 1
  while true:
    display.show(creditsPage(display.lettering, game, gameName, shown))
    let number = display.ask
    if number == doneTarget: return
    elif number == backTarget: dec shown
    elif number == nextTarget: inc shown

proc showOptions*(menus: Menus) =
  ## Show the menu until the player leaves it.
  while true:
    let menu = optionsMenu(menus.hasChoices)
    menus.display.show(menuPage(menus.display.lettering, menus.game, menu))
    let number = menus.display.ask
    if number == doneTarget: return
    case OptionsItem.clicked(number)
    of saveItem: menus.saveAndOffer
    of creditsItem: menus.display.showCredits(menus.game)
    of choicesItem:
      menus.display.showChoices(menus.store, menus.game)
      menus.store.keepPreferences(menus.display.preferences, menus.display.matchSpeed)
    of fanClubItem:
      menus.display.tell(Message(heading: gameName, photo: creditsPhoto, text: describeFanClub(),
                                 title: tr"Official Championship Manager Fanclub"))
