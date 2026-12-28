## Let the player choose a competition, or the awards.

import ../../ui/[bars, competition_menus, display]
import ../../world/[season_awards, worlds]
import ../competitions/best_players
import ../days/awards
import ../doors
import menus

proc open(menus: Menus; menu: CompetitionMenu) {.gcsafe.}

proc open(menus: Menus; item: CompetitionItem) =
  ## Show what a button leads to.
  case item.kind
  of competitionItem: menus.doors.openCompetition(menus.game.famous[item.competition])
  of playersItem: menus.showPlayerTables(menus.game.famous[item.competition])
  of minorItem: menus.open(minorMenu())

proc open(menus: Menus; menu: CompetitionMenu) =
  ## Show the menu of one part of the world until the player leaves it.
  while true:
    menus.display.show(competitionMenuPage(menus.display.lettering, menus.game, menu))
    let number = menus.display.ask
    if number == doneTarget: return
    menus.open(menu.items[number])

proc showCompetitions*(menus: Menus) =
  ## Show the menu of the parts of the world until the player leaves it.
  let (world, display) = (menus.world, menus.display)
  while true:
    display.show(topicMenuPage(display.lettering, world.game))
    let number = display.ask
    if number == doneTarget: return
    let topic = CompetitionTopic.clicked(number)
    case topic
    of monthlyAwards: display.showMonthlyAwards(world.game, world.trophies.months)
    of annualAwards: display.showAnnualAwards(world.game, world.listSeasonAwards)
    of internationalTopic .. portugueseTopic: menus.open(findMenu(topic))
