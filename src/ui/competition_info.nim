## The page about a competition, from which all others about it can be reached.

import std/options
import ../sim/games
import ../sim/competitions/competition_ranks
import display, menu, page, round_names

type CompetitionTopic* = enum
  ## What the player can look at, by the numbers of the buttons.
  nextFixtures, lastResults, wholeDraw, tables, seededTeams, europeanPlaces, automaticQualifiers,
  earlierWinners, playerTables, teamForm, attendance

const
  fewTeams = 4 ## below that there is nothing to draw
  seeded = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers, championsLeague,
            cupWinnersCup, uefaCup}
  ofCountries = {worldCup, worldCupQualifiers, europeanChampionship, europeanQualifiers}
  withoutWinner = {internationalFriendlies, under21Matches, worldCupQualifiers, europeanQualifiers}
  texts: array[CompetitionTopic, string] = ["Next Fixtures", "Last Results", "Draw",
    "Group Tables", "Seeded Teams", "UEFA Allocation", "Automatic Qualifiers",
    "Competition History", "Player Tables", "Team Form", "Club Attendance"]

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
  of wholeDraw:
    game.round(id, game.competitions[id].currentRound).name(fullStageForm) & " " & texts[topic]
  of tables:
    if game.competitions[id].kind == league and id != game.famous[dutchPlayoffs]: "League Table"
    else: texts[topic]
  else: texts[topic]

func competitionPage*(lettering: Lettering; game: Game; id: CompetitionId; photo: Photo;
                      teamsInDraw: int; forgetsDutch = false): Page =
  ## The buttons that lead to all else.
  var menu = Menu(photo: photo, title: game.competitions[id].name,
                  colors: game.competitions[id].colors, subtitle: "Competition Info")
  for topic in game.listTopics(id, teamsInDraw, forgetsDutch):
    menu.items.add MenuItem(text: game.describe(id, topic), number: ord(topic))
  menuPage(lettering, game, menu)

func qualifiersNews*(game: Game; id: CompetitionId; holder: Option[ClubId]): Message =
  ## Which countries need not qualify.
  template name(country: Option[ClubId]): string = game.clubs[country.get].englishLongName
  let host = game.competitions[id].host
  let isAlone = id == game.famous[europeanChampionship] or
    id == game.famous[worldCup] and host == holder
  result = Message(competition: some(id), title: "Automatic Qualifiers")
  result.text = host.name & " qualify as the host nation" &
    (if isAlone: ". There are no other automatic qualifiers."
     else: ", and " & holder.name & " as competition holders.")

func nothingFound*(id: CompetitionId; what: string): Message =
  Message(competition: some(id), text: "No " & what & " found", isLine: true)
