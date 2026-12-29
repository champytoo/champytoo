## The page about a competition, from which all others about it can be reached.

import std/options
import ../sim/games
import ../sim/competitions/competition_ranks
import display, languages, menu, page, round_names

type
  CompetitionTopic* = enum
    ## What the player can look at, by the numbers of the buttons.
    nextFixtures, lastResults, wholeDraw, tables, seededTeams, europeanPlaces, automaticQualifiers,
    earlierWinners, playerTables, teamForm, attendance
  Missing* = enum
    ## What a competition may not have yet.
    noSeededTeams, noFixtures, noResults, noTables

const
  fewTeams = 4 ## below that there is nothing to draw
  seeded = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers, championsLeague,
            cupWinnersCup, uefaCup}
  ofCountries = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers}
  withoutWinner = {internationalFriendlies, under21Matches, worldCupQualifiers, europeanQualifiers}

func listTopics(game: Game; id: CompetitionId; teamsInDraw: int;
                forgetsDutch: bool): seq[CompetitionTopic] =
  ## What there is to see about a competition.
  template competition: untyped = game.competitions[id]
  let isDivision = competition.kind == league and id != game.famous[dutchPlayoffs]
  let conditions: array[CompetitionTopic, bool] = [
    nextFixtures: true, lastResults: true,
    wholeDraw: game.isDrawn(id, forgetsDutch) and teamsInDraw >= fewTeams,
    tables: competition.groups > 0, seededTeams: game.isOneOf(id, seeded),
    europeanPlaces: id == game.famous[uefaCup],
    automaticQualifiers: game.isOneOf(id, ofCountries),
    earlierWinners: not game.isOneOf(id, withoutWinner) and not game.isPlayoff(id),
    playerTables: isDivision, teamForm: isDivision, attendance: isDivision]
  result = @[]
  for topic, isShown in conditions:
    if isShown: result.add topic

func describe(game: Game; id: CompetitionId; topic: CompetitionTopic): string =
  case topic
  of nextFixtures: tr"Next Fixtures"
  of lastResults: tr"Last Results"
  of wholeDraw:
    let round = game.round(id, game.competitions[id].currentRound)
    tr("{round} Draw", round = round.name(fullStageForm))
  of tables:
    if game.competitions[id].kind == league and id != game.famous[dutchPlayoffs]: tr"League Table"
    else: tr"Group Tables"
  of seededTeams: tr"Seeded Teams"
  of europeanPlaces: tr"UEFA Allocation"
  of automaticQualifiers: tr"Automatic Qualifiers"
  of earlierWinners: tr"Competition History"
  of playerTables: tr"Player Tables"
  of teamForm: tr"Team Form"
  of attendance: tr"Club Attendance"

func competitionPage*(lettering: Lettering; game: Game; id: CompetitionId; photo: Photo;
                      teamsInDraw: int; forgetsDutch = false): Page =
  ## The buttons that lead to all else.
  var menu = Menu(photo: photo, title: game.competitions[id].name,
                  colors: game.competitions[id].colors, subtitle: tr"Competition Info")
  for topic in game.listTopics(id, teamsInDraw, forgetsDutch):
    menu.items.add MenuItem(text: game.describe(id, topic), number: ord(topic))
  menuPage(lettering, game, menu)

func qualifiersNews*(game: Game; id: CompetitionId; holder: Option[ClubId]): Message =
  ## Which countries need not qualify.
  template name(country: Option[ClubId]): string = game.clubs[country.get].englishLongName
  let host = game.competitions[id].host
  let isAlone = id == game.famous[europeanChampionship] or
    id == game.famous[worldCup] and host == holder
  result = Message(competition: some(id), title: tr"Automatic Qualifiers")
  result.text = if isAlone:
    tr("{host} qualify as the host nation. There are no other automatic qualifiers.",
       host = host.name)
  else: tr("{host} qualify as the host nation, and {holder} as competition holders.",
           host = host.name, holder = holder.name)

func nothingFound*(id: CompetitionId; missing: Missing): Message =
  let text = case missing
    of noSeededTeams: tr"No seeded teams found"
    of noFixtures: tr"No fixtures found"
    of noResults: tr"No results found"
    of noTables: tr"No tables found"
  Message(competition: some(id), text: text, isLine: true)
