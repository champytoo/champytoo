## Let the player look at the awards of the seasons and at the managers of the month.

import std/options
import ../../sim/games
import ../../sim/competitions/awards
import ../../ui/[awards as awards_page, bars, display, monthly_awards]

func nextCountry(game: Game; country: Country): Option[Country] =
  ## The one that a button leads to, if there is another.
  if game.listPlayed.len > 1: some(game.countryAfter(country)) else: none(Country)

proc showAnnualAwards*(display: Display; game: Game; years: seq[AnnualAwards]) =
  ## Show the awards, from this season back, until the player leaves them.
  var country = game.chooseFirst({low(Country) .. high(Country)}).get
  var view = thisSeason
  while true:
    let next = game.nextCountry(country)
    display.show(annualAwardsPage(display.lettering, game, years, country, view, next))
    let number = display.ask
    if number == doneTarget: return
    elif number == nextCountryTarget: country = next.get
    else: view = AwardsView.clicked(number)

proc showMonthlyAwards*(display: Display; game: Game; awards: MonthlyAwards) =
  ## Show the managers of the month, first of a country that has one this month.
  let latest = awards[game.today.get.month]
  var withWinner: set[Country]
  for country, winners in latest:
    if winners.len > 0 and winners[0].isSome: withWinner.incl country
  var country = game.chooseFirst(withWinner)
  if country.isNone: return
  while true:
    let next = game.nextCountry(country.get)
    display.show(monthlyAwardsPage(display.lettering, game, awards, country.get, next))
    let number = display.ask
    if number == doneTarget: return
    elif number == nextCountryTarget: country = next
