## What players, managers and clubs are honored with, at the end of each season and month.

import ../games

type
  PlayerAward* = enum
    ## What a player can win in each country, named after those who choose him.
    byWriters, byPlayers
    toYoungPlayer ## chosen by the players too
  Winner* = object
    ## Somebody as he was when he won.
    firstName*, secondName*: string
    club*: ClubId
  DivisionAwards* = object
    manager*, topScorer*: Winner
    goals*: int
  CountryAwards* = object
    players*: array[PlayerAward, Winner]
    divisions*: seq[DivisionAwards]
    fairPlay*: ClubId
  AnnualAwards* = object
    season*: Option[int] ## the year in which it began; none if there were no awards
    european*: Winner
    countries*: array[Country, CountryAwards]
  MonthlyAward* = object
    ## The manager of the month in a division, and where they were then.
    manager*: ManagerId
    club*: ClubId
  MonthlyAwards* = array[1 .. 12, array[Country, seq[Option[MonthlyAward]]]]
    ## The last ones of each month of the year, for each division of a country.

const awardOrder* = [england, italy, scotland, germany, france, spain, netherlands, belgium,
                     portugal] ## in which countries follow each other when it is about awards

func isGiven*(awards: AnnualAwards): bool = awards.season.isSome

func listPlayed*(game: Game): seq[Country] =
  ## The countries whose leagues are played.
  result = @[]
  for country in awardOrder:
    if game.leagues[country].isPlayed: result.add country

func findCountry*(game: Game; club: ClubId): Option[Country] =
  ## The country that a club plays in, if it is one that can have leagues.
  let nation = game.clubs[club].nation
  for country in awardOrder:
    if nation == some(game.leagues[country].nations[0]): return some(country)
  none(Country)

func chooseFirst*(game: Game; withWinner: set[Country]): Option[Country] =
  ## The country to show awards of first, which has a winner if any does: that of the first person
  ## who plays and has a club in one, or else the last, but England rather than Italy or Scotland.
  const byImportance = [portugal, belgium, netherlands, spain, france, germany, england, italy,
                        scotland]
  for human in game.humans.items:
    let club = game.managers[human.manager].club
    let country = if club.isSome: game.findCountry(club.get) else: none(Country)
    if country.isSome and country.get in withWinner: return country
  for mustHaveWinner in [true, false]:
    for country in byImportance:
      if game.leagues[country].isPlayed and (country in withWinner or not mustHaveWinner):
        return some(country)
  none(Country)

func countryAfter*(game: Game; country: Country): Country =
  ## The next country whose leagues are played, and after the last one the first.
  let played = game.listPlayed
  played[(played.find(country) + 1) mod played.len]
