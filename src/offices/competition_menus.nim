## Let the player choose a competition, or the awards.

import ../mode/awards
import ../ui/[bars, competition_menus, display]
import ../world/[season_awards, worlds]
import best_players, doors, front_office

proc open(office: FrontOffice; menu: CompetitionMenu) {.gcsafe.}

proc open(office: FrontOffice; item: CompetitionItem) =
  ## Show what a button leads to.
  case item.kind
  of competitionItem: office.doors.openCompetition(office.game.famous[item.competition])
  of playersItem: office.showPlayerTables(office.game.famous[item.competition])
  of minorItem: office.open(minorMenu())

proc open(office: FrontOffice; menu: CompetitionMenu) =
  ## Show the menu of one part of the world until the player leaves it.
  while true:
    office.display.show(competitionMenuPage(office.display.lettering, office.game, menu))
    let number = office.display.ask
    if number == doneTarget: return
    office.open(menu.items[number])

proc showCompetitions*(office: FrontOffice) =
  ## Show the menu of the parts of the world until the player leaves it.
  let (world, display) = (office.world, office.display)
  while true:
    display.show(topicMenuPage(display.lettering, world.game))
    let number = display.ask
    if number == doneTarget: return
    let topic = CompetitionTopic.clicked(number)
    case topic
    of monthlyAwards: display.showMonthlyAwards(world.game, world.trophies.months)
    of annualAwards: display.showAnnualAwards(world.game, world.listSeasonAwards)
    of internationalTopic .. portugueseTopic: office.open(findMenu(topic))
