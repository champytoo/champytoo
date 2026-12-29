## The menu of the parts of the world that have competitions, and for each the menu of those.

import std/options
import ../sim/games
import languages, page, page_parts

type
  CompetitionTopic* = enum
    ## What the first menu offers. The values are the numbers of its buttons.
    internationalTopic, europeanTopic, englishTopic, scottishTopic, italianTopic, germanTopic,
    frenchTopic, spanishTopic, dutchTopic, belgianTopic, portugueseTopic, monthlyAwards,
    annualAwards
  ItemKind* = enum
    competitionItem, playersItem, minorItem
  CompetitionItem* = object
    ## A button of a second menu.
    text*: Text
    case kind*: ItemKind
    of competitionItem, playersItem: competition*: FamousCompetition
    of minorItem: discard
  CompetitionMenu* = object
    title: string
    photo: Photo
    colorsOf: FamousCompetition ## whose colors the title has
    items*: seq[CompetitionItem]

const topicNames: array[CompetitionTopic, Text] = [
  english"International Competition", english"European Competition", english"English Competition",
  english"Scottish Competition", english"Italian Competition", english"German Competition",
  english"French Competition", english"Spanish Competition", english"Dutch Competition",
  english"Belgian Competition", english"Portuguese Competition", english"Monthly Awards",
  english"Annual Awards"]

const minorCompetitions = CompetitionItem(text: english"Minor Competitions", kind: minorItem)

func item(text: Text; competition: FamousCompetition): CompetitionItem =
  CompetitionItem(text: text, kind: competitionItem, competition: competition)

func playersOf(competition: FamousCompetition): CompetitionItem =
  CompetitionItem(text: english"Player Tables", kind: playersItem, competition: competition)

func newMenu(photos: string; photoCount: int; items: varargs[CompetitionItem]): CompetitionMenu =
  ## A menu with the colors of its first competition.
  CompetitionMenu(items: @items, colorsOf: items[0].competition,
                  photo: Photo(series: photos, count: photoCount))

const menus: array[internationalTopic .. portugueseTopic, CompetitionMenu] = [
  internationalTopic: newMenu("INT_", 49, item(english"World Cup Finals", worldCup),
    item(english"World Cup Quals", worldCupQualifiers),
    item(english"Euro Champ Finals", europeanChampionship),
    item(english"Euro Champ Quals", europeanQualifiers),
    item(english"International Friendlies", internationalFriendlies),
    item(english"Under 21 Matches", under21Matches), playersOf(europeanQualifiers)),
  europeanTopic: newMenu("EUR_", 8, item(english"Champions League", championsLeague),
    item(english"Cup Winners Cup", cupWinnersCup), item(english"UEFA Cup", uefaCup),
    item(english"European Super Cup", europeanSuperCup),
    item(english"World Club Cup", worldClubCup),
    playersOf(championsLeague)),
  englishTopic: newMenu("ENG_", 8, item(english"Premier Division", englishPremier),
    item(english"Division One", englishFirst), item(english"Division Two", englishSecond),
    item(english"Division Three", englishThird), item(english"FA Challenge Cup", faCup),
    item(english"League Cup", englishLeagueCup), minorCompetitions),
  scottishTopic: newMenu("SCO_", 5, item(english"Premier Division", scottishPremier),
    item(english"Division One", scottishFirst), item(english"Division Two", scottishSecond),
    item(english"Division Three", scottishThird), item(english"FA Cup", scottishCup),
    item(english"League Cup", scottishLeagueCup),
    item(english"League Challenge Cup", scottishChallengeCup)),
  italianTopic: newMenu("ITA_", 9, item(english"Serie A", italianFirst),
    item(english"Serie B", italianSecond), item(english"Coppa Italia", italianCup),
    item(english"Suppacoppa Italia", italianSuperCup)),
  germanTopic: newMenu("GER_", 7, item(english"Division 1", germanFirst),
    item(english"Division 2", germanSecond), item(english"German Cup", germanCup),
    item(english"German Liga-Cup", germanLeagueCup)),
  frenchTopic: newMenu("FRE_", 7, item(english"Division 1", frenchFirst),
    item(english"Division 2", frenchSecond), item(english"Coupe de France", frenchCup),
    item(english"Coupe de la Ligue", frenchLeagueCup)),
  spanishTopic: newMenu("SPA_", 5, item(english"Primera División", spanishFirst),
    item(english"Segunda División", spanishSecond), item(english"Copa del Rey", spanishCup),
    item(english"Súper Cópa", spanishSuperCup)),
  dutchTopic: newMenu("HOL_", 6, item(english"Division 1", dutchFirst),
    item(english"Division 2", dutchSecond), item(english"Dutch Cup", dutchCup),
    item(english"Super Cup", dutchSuperCup), item(english"Playoffs", dutchPlayoffs)),
  belgianTopic: newMenu("BEL_", 6, item(english"Division 1", belgianFirst),
    item(english"Division 2", belgianSecond), item(english"Belgian Cup", belgianCup),
    item(english"Playoffs", belgianPlayoffs), item(english"Super Cup", belgianSuperCup)),
  portugueseTopic: newMenu("POR_", 1, item(english"Division 1", portugueseFirst),
    item(english"Division 2", portugueseSecond), item(english"Portuguese Cup", portugueseCup),
    item(english"Other", portugueseOther))]

func findMenu*(topic: range[internationalTopic .. portugueseTopic]): CompetitionMenu =
  ## The second menu for a topic.
  result = menus[topic]
  result.title = topicNames[topic].tr

func minorMenu*(): CompetitionMenu =
  ## What the English menu leads on to.
  CompetitionMenu(title: tr"English Minor Competitions", colorsOf: englishPremier,
                  photo: Photo(file: "low_div.pcx"),
                  items: @[item(english"W/Screen Shield", windscreenShield),
                           item(english"FA Charity Shield", charityShield)])

func competitionMenuPage*(lettering: Lettering; game: Game; menu: CompetitionMenu): Page =
  ## A second menu. The number of each button is the place of its item.
  var shown = Menu(photo: menu.photo, title: menu.title, subtitle: tr"Select Competition",
                   colors: game.competitions[game.famous[menu.colorsOf]].colors)
  for number, item in menu.items: shown.items.add MenuItem(text: item.text.tr, number: number)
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
  var menu = Menu(photo: Photo(file: "trophy2.pcx"), title: tr"Competition Info",
                  subtitle: tr"Select Type")
  for topic in CompetitionTopic:
    let country = topic.findCountry
    if country.isNone or game.leagues[country.get].isPlayed:
      menu.items.add MenuItem(text: topicNames[topic].tr, number: ord(topic))
  menuPage(lettering, game, menu)
