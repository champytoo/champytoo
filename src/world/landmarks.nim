## The teams and competitions that the rules know by name, found among those of a game.

import std/tables
import ../sim/[games, name_book]
import ../sim/competitions/[league_plans, official_competitions]
from ../sim/start/team_intake import unknownClub

type
  Landmarks = object
    ## What belongs to a country with leagues.
    nations: seq[string]
    divisions: seq[FamousCompetition]
    lowerDivision, friendlies: string ## by their marks

const
  ofCountries: array[Country, Landmarks] = [
    Landmarks(nations: @["England", "Wales", "Republic Of Ireland", "Northern Ireland"],
              divisions: @[englishPremier, englishFirst, englishSecond, englishThird],
              lowerDivision: "ENL", friendlies: "EFR"),
    Landmarks(nations: @["Scotland"],
              divisions: @[scottishPremier, scottishFirst, scottishSecond, scottishThird],
              lowerDivision: "SNL", friendlies: "SFR"),
    Landmarks(nations: @["Germany"], divisions: @[germanFirst, germanSecond],
              lowerDivision: "GNL", friendlies: "GFR"),
    Landmarks(nations: @["France"], divisions: @[frenchFirst, frenchSecond],
              lowerDivision: "FNL", friendlies: "FFR"),
    Landmarks(nations: @["Italy"], divisions: @[italianFirst, italianSecond],
              lowerDivision: "ISC", friendlies: "IFR"),
    Landmarks(nations: @["Spain"], divisions: @[spanishFirst, spanishSecond],
              lowerDivision: "SPN", friendlies: "SPF"),
    Landmarks(nations: @["Holland"], divisions: @[dutchFirst, dutchSecond],
              lowerDivision: "HNL", friendlies: "HFR"),
    Landmarks(nations: @["Belgium"], divisions: @[belgianFirst, belgianSecond],
              lowerDivision: "BNL", friendlies: "BFR"),
    Landmarks(nations: @["Portugal"], divisions: @[portugueseFirst, portugueseSecond],
              lowerDivision: "PNL", friendlies: "PFR")]
  specialNations: array[SpecialNation, string] = ["England", "Scotland", "Portugal", "Jamaica",
    "Mozambique", "Angola", "Brazil"]
  greatRivals = [@["Benfica", "Sporting Lisbon", "FC Porto"], @["Liverpool", "Man Utd"],
                 @["Real Madrid", "Barcelona"]]

static: # or it would only be noticed on the first day of a season
  for landmarks in ofCountries:
    for division in landmarks.divisions: doAssert division.hasPlan, $division & " has no plan"

func playedLeagues*(game: Game): set[Country] =
  result = {}
  for country, league in game.leagues:
    if league.isPlayed: result.incl country

func findUnknownClub*(index: NameIndex): ClubId = index.findTeam(unknownClub).get
  ## The club of all those whose club is not in the game.

func findCompetitions*(game: var Game; numbers: Table[string, CompetitionId]) =
  ## Note which competitions are the known ones, by the marks of all. One that is not in the game
  ## has the number of the first.
  for competition, mark in competitionMarks: game.famous[competition] = numbers.getOrDefault(mark)
  for country, landmarks in ofCountries:
    template league: untyped = game.leagues[country]
    league.divisions.setLen(0)
    for division in landmarks.divisions: league.divisions.add game.famous[division]
    league.lowerDivision = numbers.getOrDefault(landmarks.lowerDivision)
    league.friendlies = numbers.getOrDefault(landmarks.friendlies)
  game.withoutLateRounds = @[game.famous[europeanSuperCup], game.famous[worldClubCup]]
  game.friendlies = @[game.famous[internationalFriendlies], game.famous[foreignFriendlies]]
  for league in game.leagues:
    if league.isPlayed: game.friendlies.add league.friendlies

func findTeams*(game: var Game; book: NameBook; mixesUpClubs: bool) =
  ## Note which teams are the known ones.
  let (clubsByName, nationsByName) = (book.index(clubs), book.index(nations))
  let unknown = clubsByName.findUnknownClub
  func findClub(name: string): ClubId =
    clubsByName.findTeam(if mixesUpClubs: name.misname else: name).get(unknown)
  game.minorTeam = some(unknown)
  game.retired = some(findClub("Retired"))
  game.nonLeague = some(findClub("Non League"))
  game.freeTransfer = some(findClub("Free Transfer"))
  game.schoolboy = some(findClub("Schoolboy"))
  game.unattached = @[unknown, game.nonLeague.get]
  game.waysOut = @[game.freeTransfer.get, game.schoolboy.get]
  game.standIns = @[game.retired.get] & game.unattached & game.waysOut
  for i, names in greatRivals:
    game.greatRivals[i].setLen(0)
    for name in names: game.greatRivals[i].add findClub(name)
  for country, landmarks in ofCountries:
    game.leagues[country].nations.setLen(0)
    for name in landmarks.nations:
      let nation = nationsByName.findTeam(name)
      if nation.isSome: game.leagues[country].nations.add nation.get
  for nation, name in specialNations: game.specialNations[nation] = nationsByName.findTeam(name)
