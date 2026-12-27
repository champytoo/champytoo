## The menu of the parts of the world that have competitions, and for each the menu of those.

import std/options
import ../sim/games
import menu, page

type
  CompetitionTopic* = enum
    ## What the first menu offers. The values are the numbers of its buttons.
    internationalTopic = "International", europeanTopic = "European", englishTopic = "English"
    scottishTopic = "Scottish", italianTopic = "Italian", germanTopic = "German"
    frenchTopic = "French", spanishTopic = "Spanish", dutchTopic = "Dutch"
    belgianTopic = "Belgian", portugueseTopic = "Portuguese"
    monthlyAwards = "Monthly Awards", annualAwards = "Annual Awards"
  ItemKind* = enum
    competitionItem, playersItem, minorItem
  CompetitionItem* = object
    ## A button of a second menu.
    text*: string
    case kind*: ItemKind
    of competitionItem, playersItem: competition*: FamousCompetition
    of minorItem: discard
  CompetitionMenu* = object
    title: string
    photo: Photo
    colorsOf: FamousCompetition ## whose colors the title has
    items*: seq[CompetitionItem]

const minorCompetitions = CompetitionItem(text: "Minor Competitions", kind: minorItem)

func item(text: string; competition: FamousCompetition): CompetitionItem =
  CompetitionItem(text: text, kind: competitionItem, competition: competition)

func playersOf(competition: FamousCompetition): CompetitionItem =
  CompetitionItem(text: "Player Tables", kind: playersItem, competition: competition)

func newMenu(topic: CompetitionTopic; photos: string; photoCount: int;
             items: varargs[CompetitionItem]): CompetitionMenu =
  ## A menu with the colors of its first competition.
  CompetitionMenu(title: $topic & " Competition", items: @items, colorsOf: items[0].competition,
                  photo: Photo(series: photos, count: photoCount))

func findMenu*(topic: range[internationalTopic .. portugueseTopic]): CompetitionMenu =
  ## The second menu for a topic.
  case topic
  of internationalTopic:
    result = newMenu(topic, "INT_", 49, item("World Cup Finals", worldCup),
      item("World Cup Quals", worldCupQualifiers), item("Euro Champ Finals", europeanChampionship),
      item("Euro Champ Quals", europeanQualifiers),
      item("International Friendlies", internationalFriendlies),
      item("Under 21 Matches", under21Matches), playersOf(europeanQualifiers))
  of europeanTopic:
    result = newMenu(topic, "EUR_", 8, item("Champions League", championsLeague),
      item("Cup Winners Cup", cupWinnersCup), item("UEFA Cup", uefaCup),
      item("European Super Cup", europeanSuperCup), item("World Club Cup", worldClubCup),
      playersOf(championsLeague))
  of englishTopic:
    result = newMenu(topic, "ENG_", 8, item("Premier Division", englishPremier),
      item("Division One", englishFirst), item("Division Two", englishSecond),
      item("Division Three", englishThird), item("FA Challenge Cup", faCup),
      item("League Cup", englishLeagueCup), minorCompetitions)
  of scottishTopic:
    result = newMenu(topic, "SCO_", 5, item("Premier Division", scottishPremier),
      item("Division One", scottishFirst), item("Division Two", scottishSecond),
      item("Division Three", scottishThird), item("FA Cup", scottishCup),
      item("League Cup", scottishLeagueCup), item("League Challenge Cup", scottishChallengeCup))
  of italianTopic:
    result = newMenu(topic, "ITA_", 9, item("Serie A", italianFirst),
      item("Serie B", italianSecond), item("Coppa Italia", italianCup),
      item("Suppacoppa Italia", italianSuperCup))
  of germanTopic:
    result = newMenu(topic, "GER_", 7, item("Division 1", germanFirst),
      item("Division 2", germanSecond), item("German Cup", germanCup),
      item("German Liga-Cup", germanLeagueCup))
  of frenchTopic:
    result = newMenu(topic, "FRE_", 7, item("Division 1", frenchFirst),
      item("Division 2", frenchSecond), item("Coupe de France", frenchCup),
      item("Coupe de la Ligue", frenchLeagueCup))
  of spanishTopic:
    result = newMenu(topic, "SPA_", 5, item("Primera División", spanishFirst),
      item("Segunda División", spanishSecond), item("Copa del Rey", spanishCup),
      item("Súper Cópa", spanishSuperCup))
  of dutchTopic:
    result = newMenu(topic, "HOL_", 6, item("Division 1", dutchFirst),
      item("Division 2", dutchSecond), item("Dutch Cup", dutchCup),
      item("Super Cup", dutchSuperCup), item("Playoffs", dutchPlayoffs))
  of belgianTopic:
    result = newMenu(topic, "BEL_", 6, item("Division 1", belgianFirst),
      item("Division 2", belgianSecond), item("Belgian Cup", belgianCup),
      item("Playoffs", belgianPlayoffs), item("Super Cup", belgianSuperCup))
  of portugueseTopic:
    result = newMenu(topic, "POR_", 1, item("Division 1", portugueseFirst),
      item("Division 2", portugueseSecond), item("Portuguese Cup", portugueseCup),
      item("Other", portugueseOther))

func minorMenu*(): CompetitionMenu =
  ## What the English menu leads on to.
  CompetitionMenu(title: "English Minor Competitions", colorsOf: englishPremier,
                  photo: Photo(file: "low_div.pcx"),
                  items: @[item("W/Screen Shield", windscreenShield),
                           item("FA Charity Shield", charityShield)])

func competitionMenuPage*(lettering: Lettering; game: Game; menu: CompetitionMenu): Page =
  ## A second menu. The number of each button is the place of its item.
  var shown = Menu(photo: menu.photo, title: menu.title, subtitle: "Select Competition",
                   colors: game.competitions[game.famous[menu.colorsOf]].colors)
  for number, item in menu.items: shown.items.add MenuItem(text: item.text, number: number)
  menuPage(lettering, game, shown)

func findCountry(topic: CompetitionTopic): Option[Country] =
  case topic
  of internationalTopic, europeanTopic, monthlyAwards, annualAwards: none(Country)
  of englishTopic: some(england)
  of scottishTopic: some(scotland)
  of italianTopic: some(italy)
  of germanTopic: some(germany)
  of frenchTopic: some(france)
  of spanishTopic: some(spain)
  of dutchTopic: some(netherlands)
  of belgianTopic: some(belgium)
  of portugueseTopic: some(portugal)

func topicMenuPage*(lettering: Lettering; game: Game): Page =
  ## The first menu, with the countries whose leagues are played.
  var menu = Menu(photo: Photo(file: "trophy2.pcx"), title: "Competition Info",
                  subtitle: "Select Type")
  for topic in CompetitionTopic:
    let country = topic.findCountry
    if country.isNone or game.leagues[country.get].isPlayed:
      let ending = if topic in {monthlyAwards, annualAwards}: "" else: " Competition"
      menu.items.add MenuItem(text: $topic & ending, number: ord(topic))
  menuPage(lettering, game, menu)
