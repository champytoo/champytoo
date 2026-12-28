## The pages about those who made the game.

import std/[options, strutils]
import ../sim/[games, teams]
import ../sim/teams/team_names
import bars, names, page, paragraphs, researchers

const
  creditsPhoto* = Photo(file: "por_cp.pcx")
  backTarget* = 1
  nextTarget* = 2
  developerPages = 2
  rows = 16 ## of researchers on a page
  creditsPageCount* = developerPages + everyResearcher.len div rows

  boxArea = area(20, 120, 601, 301)
  textRow = area(30, 130, 580, 23)
  boxMargin = 2
  columnWeights = [1, 5] ## places and names
  buttonWeights = [1, 3, 1]

  developers: array[1 .. developerPages, string] = [
    "$1 was developed by Sports Interactive Ltd between September 1994 and September 1997, " &
    "with all design and programming by Paul and Oliver Collyer. > >" &
    "Research into almost 20,000 players and 2,500 teams worldwide was co-ordinated by " &
    "Mark Woodger. > >" &
    "The main researchers were Steven De Wispelaere (Belgium), Jesper Krogsgaard (Denmark), " &
    "Christophe Romero (France), Ferhat Atabey (Germany), Arno Bakker (Holland), " &
    "Christian Scarpellini (Italy), Rune Berg (Norway), Francisco Leitão (Portugal) and " &
    "Ivan Abella Villar (Spain).",
    "General research was undertaken by Graham Miles and James Elkington. > >" &
    "Playtesting was done by Marc Vaughan, Hugh Barnett, Alex Deacon, Patrick McCarthy, " &
    "Kris Hall, Miles, Mind Compression Group, CM2 CIX Conference Members and the Eidos " &
    "Testing Team. > >" &
    "The manual was written by Alex Deacon, and the installation program was written by " &
    "Marc Vaughan and Paul Norman."]

func describePlace(game: Game; place: string): string =
  ## The name that a team has in this game, for one that is in it.
  let team = game.findTeam(place)
  if team.isSome and game.isReal(team.get): game.clubs[team.get].englishShortName else: place

func addResearchers(page: var Page; game: Game; number: int) =
  ## The part of the list with this number, from 0.
  let lines = boxArea.inside(boxMargin).rows(rows)
  for row, line in lines:
    let group = everyResearcher[number * rows + row]
    let columns = line.columns(columnWeights)
    page.addBox(columns[0], box(darkBlue))
    page.writeLeft(columns[0], " " & game.describePlace(group.place),
                   style(small, white).onBox(darkBlue))
    page.writeLeft(columns[1], "   " & group.names.joinNames, style(small, white))

func addButtons(page: var Page; shown: int) =
  ## The button to leave, and those to the pages before and after.
  let back = barButton(some(backTarget), @["<< Back"], medium)
  let next = barButton(some(nextTarget), @["Next >>"], medium)
  if shown == 1: page.addBar(bottomBar, [doneButton, next], buttonWeights[1 .. 2])
  elif shown == creditsPageCount: page.addBar(bottomBar, [back, doneButton], buttonWeights[0 .. 1])
  else: page.addBar(bottomBar, [back, doneButton, next], buttonWeights)
  page.letTurn(backTarget, nextTarget)
  page.opening.screen = "Credits"

func creditsPage*(lettering: Lettering; game: Game; gameName: string; shown: int): Page =
  ## The page with the number `shown`, from 1.
  result = newPage(lettering, creditsPhoto)
  let isAboutDevelopers = shown <= developerPages
  result.addTitle(gameName)
  result.addSubtitle(if isAboutDevelopers: "Development Team" else: "Other Researchers")
  result.addShade(boxArea)
  if isAboutDevelopers:
    result.addParagraphs(textRow, developers[shown] % gameName, style(large, silver))
  else: result.addResearchers(game, shown - developerPages - 1)
  result.addButtons(shown)
