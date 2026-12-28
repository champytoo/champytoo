## Saving, the credits and the fan club.

import ../mode/game_options
import ../ui/[bars, credits, display, main_menu, menu, notices]
import ../world/[game_store, worlds]
import doors, front_office

const fanClubText = "The Sports Interactive team are delighted to support this long-awaited fan " &
  "club which has been set up by Marc Duffy (Doubli) and J.S Foo (Plastiqe), who have followed " &
  "the game since its very release back in 1992. Everything you need to know about the fan-club " &
  "can be found at the Techcities UK Official Championship Manager Fan Club : > >" &
  "http://www.techcities.co.uk"

proc saveAndOffer(office: FrontOffice) =
  ## Save the game, and ask whether that was all for today.
  office.save(isSilent = false)
  if office.display.confirm(Message(heading: gameName, title: "Quit Game", isLine: true,
                                    text: "Quit and return to DOS/Windows ?")):
    office.doors.leave()

proc showCredits(display: Display; game: Game) =
  ## Let the player read who made the game.
  var shown = 1
  while true:
    display.show(creditsPage(display.lettering, game, gameName, shown))
    let number = display.ask
    if number == doneTarget: return
    elif number == backTarget: dec shown
    elif number == nextTarget: inc shown

proc showOptions*(office: FrontOffice) =
  ## Show the menu until the player leaves it.
  while true:
    let menu = optionsMenu(office.hasChoices)
    office.display.show(menuPage(office.display.lettering, office.game, menu))
    let number = office.display.ask
    if number == doneTarget: return
    case OptionsItem.clicked(number)
    of saveItem: office.saveAndOffer
    of creditsItem: office.display.showCredits(office.game)
    of choicesItem:
      office.display.showChoices(office.game)
      office.store.keepPreferences(office.display.preferences, office.display.matchSpeed)
    of fanClubItem:
      office.display.tell(Message(heading: gameName, title: "Official Championship Manager Fanclub",
                                  text: fanClubText, photo: creditsPhoto))
