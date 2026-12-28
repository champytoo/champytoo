## The countries of the invented game, and how their leagues are made up. The countries are the
## real ones, as the port asks for them by name; how good they are is made up.

import sim/competitions/famous_competitions

type
  CountryNames* = object
    name*, shortName*, nationality*: string
    region*: string
    isInUnion*: bool ## the European one, in 1997
  LeagueShape* = object
    ## How many clubs a division has.
    code*: string
    clubs*: int
    hasMatches*: bool ## Clubs that play below the divisions of the game have none.
  Leagues* = object
    country*: string
    divisions*: seq[LeagueShape] ## from the best one down

func land(name, nationality, region: string; isInUnion = false; shortName = ""): CountryNames =
  CountryNames(name: name, shortName: if shortName == "": name else: shortName,
               nationality: nationality, region: region, isInUnion: isInUnion)

func shape(division: FamousCompetition; clubs: int): LeagueShape =
  LeagueShape(code: competitionMarks[division], clubs: clubs, hasMatches: true)

func lower(code: string): LeagueShape = LeagueShape(code: code, clubs: 40)
  ## Enough clubs to fill up the cup of a country.

func leagues(country: string; divisions: varargs[LeagueShape]): Leagues =
  Leagues(country: country, divisions: @divisions)

const
  britain = "GREAT BRITAIN"
  scandinavia = "SCANDINAVIA"
  north = "NORTHERN EUROPE"
  east = "EASTERN EUROPE"
  balkan = "BALKAN"
  south = "SOUTHERN EUROPE"
  german = "GERMANY"
  lowCountries = "LOW COUNTRIES"
  russian = "RUSSIA"

  ofEurope* = @[
    land("England", "English", britain, true), land("Scotland", "Scottish", britain, true),
    land("Wales", "Welsh", britain, true),
    land("Northern Ireland", "Northern Irish", britain, true),
    land("Republic Of Ireland", "Irish", britain, true, shortName = "Eire"),
    land("Germany", "German", german, true), land("Austria", "Austrian", german, true),
    land("Switzerland", "Swiss", german), land("Liechtenstein", "Liechtensteiner", german),
    land("France", "French", "FRANCE", true), land("Italy", "Italian", "ITALY", true),
    land("San Marino", "Sammarinese", "ITALY"), land("Spain", "Spanish", "SPAIN", true),
    land("Portugal", "Portuguese", "SPAIN", true), land("Holland", "Dutch", lowCountries, true),
    land("Belgium", "Belgian", lowCountries, true),
    land("Luxembourg", "Luxembourger", lowCountries, true),
    land("Denmark", "Danish", scandinavia, true), land("Sweden", "Swedish", scandinavia, true),
    land("Norway", "Norwegian", scandinavia), land("Finland", "Finnish", scandinavia, true),
    land("Iceland", "Icelandic", scandinavia), land("Faroe Islands", "Faroese", scandinavia),
    land("Estonia", "Estonian", north), land("Latvia", "Latvian", north),
    land("Lithuania", "Lithuanian", north), land("Poland", "Polish", east),
    land("Czech Republic", "Czech", east), land("Slovakia", "Slovak", east),
    land("Hungary", "Hungarian", east), land("Romania", "Romanian", east),
    land("Bulgaria", "Bulgarian", balkan), land("Yugoslavia", "Yugoslav", balkan),
    land("Croatia", "Croatian", balkan), land("Slovenia", "Slovenian", balkan),
    land("Bosnia", "Bosnian", balkan), land("Macedonia", "Macedonian", balkan),
    land("Albania", "Albanian", balkan), land("Greece", "Greek", south, true),
    land("Turkey", "Turkish", south), land("Cyprus", "Cypriot", south),
    land("Malta", "Maltese", south), land("Israel", "Israeli", south),
    land("Russia", "Russian", russian), land("Ukraine", "Ukrainian", russian),
    land("Bielorussia", "Belarusian", russian), land("Moldova", "Moldovan", russian),
    land("Georgia", "Georgian", russian), land("Armenia", "Armenian", russian),
    land("Azerbaijan", "Azerbaijani", russian)]

  ofOtherContinents* = {
    "AFRICA": @[land("Morocco", "Moroccan", "NORTH AFRICA"),
                land("Tunisia", "Tunisian", "NORTH AFRICA"),
                land("Egypt", "Egyptian", "NORTH AFRICA"),
                land("Algeria", "Algerian", "NORTH AFRICA"),
                land("Nigeria", "Nigerian", "CENTRAL AFRICA"),
                land("Cameroon", "Cameroonian", "CENTRAL AFRICA"),
                land("Ghana", "Ghanaian", "CENTRAL AFRICA"),
                land("Angola", "Angolan", "SOUTH AFRICA"),
                land("Mozambique", "Mozambican", "SOUTH AFRICA"),
                land("South Africa", "South African", "SOUTH AFRICA")],
    "ASIA": @[land("Japan", "Japanese", "ASIA"), land("South Korea", "South Korean", "ASIA"),
              land("China", "Chinese", "ASIA"), land("Iran", "Iranian", "MIDDLE EAST"),
              land("Saudi Arabia", "Saudi", "MIDDLE EAST"),
              land("Kuwait", "Kuwaiti", "MIDDLE EAST")],
    "CONCACAF": @[land("USA", "American", "NORTH AMERICA"),
                  land("Canada", "Canadian", "NORTH AMERICA"),
                  land("Mexico", "Mexican", "CENTRAL AMERICA"),
                  land("Costa Rica", "Costa Rican", "CENTRAL AMERICA"),
                  land("Jamaica", "Jamaican", "CARIBBEAN"),
                  land("Trinidad", "Trinidadian", "CARIBBEAN")],
    "OCEANIA": @[land("Australia", "Australian", "OCEANIA"),
                 land("New Zealand", "New Zealander", "OCEANIA")],
    "SOUTH AMERICA": @[land("Brazil", "Brazilian", "BRAZIL"),
                       land("Argentina", "Argentinian", "SOUTH AMERICA"),
                       land("Uruguay", "Uruguayan", "SOUTH AMERICA"),
                       land("Paraguay", "Paraguayan", "SOUTH AMERICA"),
                       land("Colombia", "Colombian", "SOUTH AMERICA"),
                       land("Chile", "Chilean", "SOUTH AMERICA"),
                       land("Peru", "Peruvian", "SOUTH AMERICA"),
                       land("Ecuador", "Ecuadorian", "SOUTH AMERICA"),
                       land("Bolivia", "Bolivian", "SOUTH AMERICA")]}

  extinct* = @[
    ## Those that are no more, but were in the finals of tournaments.
    land("West Germany", "", "WESTERN EUROPE", shortName = "W Germany"),
    land("Soviet Union", "", "EASTERN EUROPE", shortName = "USSR"),
    land("Czechoslovakia", "", "EASTERN EUROPE")]

  withLeagues* = @[
    leagues("England", shape(englishPremier, 20), shape(englishFirst, 24),
            shape(englishSecond, 24), shape(englishThird, 24), lower("ENL")),
    leagues("Scotland", shape(scottishPremier, 10), shape(scottishFirst, 10),
            shape(scottishSecond, 10), shape(scottishThird, 10), lower("SNL")),
    leagues("Germany", shape(germanFirst, 18), shape(germanSecond, 18), lower("GNL")),
    leagues("France", shape(frenchFirst, 18), shape(frenchSecond, 22), lower("FNL")),
    leagues("Italy", shape(italianFirst, 18), shape(italianSecond, 20), lower("ISC")),
    leagues("Spain", shape(spanishFirst, 20), shape(spanishSecond, 22), lower("SPN")),
    leagues("Holland", shape(dutchFirst, 18), shape(dutchSecond, 18), lower("HNL")),
    leagues("Belgium", shape(belgianFirst, 18), shape(belgianSecond, 18), lower("BNL")),
    leagues("Portugal", shape(portugueseFirst, 18), shape(portugueseSecond, 18), lower("PNL"))]
