## Show what a manager has done, until the player leaves the page.

import std/options
import ../../sim/games
import ../../sim/managers/career_notes
import ../../ui/[bars, display, manager_career]

proc askForButton(display: Display; career: CareerPage): int =
  ## Wait for a button that leads to something else than what is shown.
  while true:
    result = display.ask(ignored = some(ord(career.topic)))
    let isPastEnd = result == previousTarget and career.shown == 1 or
      result == nextTarget and career.shown == career.pageCount
    if not isPastEnd: return

proc showManagerCareer*(display: Display; game: Game; manager: ManagerId;
                        notes: sink seq[CareerNote]; writesWrongPlaces: bool) =
  ## Show all notes about him at first, and then those that the player chooses. They are a copy
  ## (`sink`), as the pages that this one leads to can add some.
  var career = CareerPage(manager: manager, notes: notes, shown: 1,
                          writesWrongPlaces: writesWrongPlaces)
  while true:
    display.show(managerCareerPage(display.lettering, game, career))
    let number = display.askForButton(career)
    case number
    of doneTarget: return
    of previousTarget: dec career.shown
    of nextTarget: inc career.shown
    else:
      career.topic = CareerTopic.clicked(number)
      career.notes = notes.about(career.topic)
      career.shown = 1
