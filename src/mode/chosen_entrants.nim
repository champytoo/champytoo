## Letting chance and strength decide who of a country comes into a competition.

import ../sim/likely_entrants
import competition_office

export likely_entrants

proc chooseEntrant*(office: CompetitionOffice; search: EntrantSearch): Option[ClubId] =
  ## One of the best clubs that is free. All clubs have to be known as they are now.
  var random = office.readRandom
  result = office.game.findEntrant(search, random)
  office.storeRandom(random)

proc chooseFromBelow*(office: CompetitionOffice; nation: ClubId;
                      below, competition: CompetitionId; luck = 0): ClubId =
  ## The same for a competition of a country that needs a club from below its divisions.
  office.refreshClubs
  office.chooseEntrant(EntrantSearch(nation: nation, below: some(below), luck: luck,
                                     taken: office.readEntrants(competition))).get
