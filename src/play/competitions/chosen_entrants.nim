## Letting chance and strength decide who of a country comes into a competition.

import ../../sim/competitions/likely_entrants
import organizer

export likely_entrants

proc chooseEntrant*(organizer: Organizer; search: EntrantSearch): Option[ClubId] =
  ## One of the best clubs that is free. All clubs have to be known as they are now.
  result = organizer.game.findEntrant(search, organizer.random)

proc chooseFromBelow*(organizer: Organizer; nation: ClubId;
                      below, competition: CompetitionId; luck = 0): ClubId =
  ## The same for a competition of a country that needs a club from below its divisions.
  organizer.chooseEntrant(EntrantSearch(nation: nation, below: some(below), luck: luck,
                                        taken: organizer.entrantsOf(competition))).get
