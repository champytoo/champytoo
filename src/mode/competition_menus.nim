## Let the player choose a competition.

import ../sim/games
import ../ui/[bars, competition_menus, display]
import front_office

proc open(office: FrontOffice; game: Game; menu: CompetitionMenu) {.gcsafe.}

proc open(office: FrontOffice; game: Game; item: CompetitionItem) =
  ## Show what a button leads to.
  case item.kind
  of competitionItem: office.openCompetition(game.famous[item.competition])
  of playersItem: office.openPlayerTables(game.famous[item.competition])
  of minorItem: office.open(game, minorMenu())

proc open(office: FrontOffice; game: Game; menu: CompetitionMenu) =
  ## Show the menu of one part of the world until the player leaves it.
  while true:
    office.display.show(competitionMenuPage(office.display.lettering, office.readGame, menu))
    let number = office.display.ask
    if number == doneTarget: return
    office.open(game, menu.items[number])

proc showCompetitions*(office: FrontOffice) =
  ## Show the menu of the parts of the world until the player leaves it.
  while true:
    let game = office.readGame
    office.display.show(topicMenuPage(office.display.lettering, game))
    let number = office.display.ask
    if number == doneTarget: return
    let topic = CompetitionTopic.clicked(number)
    case topic
    of monthlyAwards: office.open(monthlyAwardsPage)
    of annualAwards: office.open(annualAwardsPage)
    of internationalTopic .. portugueseTopic: office.open(game, findMenu(topic))
