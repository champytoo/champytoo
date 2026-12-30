## The pages about those who made the game, and who found out about its players.

import std/[options, strutils]
import ../sim/[games, teams]
import ../sim/teams/team_kinds
import languages, names, page, page_parts, researchers

const
  creditsPhoto = Photo(file: "por_cp.pcx")
  backTarget* = 1
  nextTarget* = 2
  developerPages = 2
  rows = 16 ## of researchers on a page
  originalPages = developerPages + everyResearcher.len div rows
  address = "https://github.com/champytoo/champytoo"

  boxArea = area(20, 120, 601, 301)
  textRow = area(30, 130, 580, 23)
  boxMargin = 2
  columnWeights = [1, 5] ## places and names
  buttonWeights = [1, 3, 1]

func countCreditsPages*(version: string): int =
  ## The original's, and before them one about ChampyToo if it has a `version`.
  if version == "": originalPages else: originalPages + 1

func describeProgram(version: string): string =
  ## What ChampyToo is, and where to report what is wrong with it.
  [tr("This is version {version} of ChampyToo, a modern reimplementation of Championship " &
      "Manager 97/98.", version = version),
   tr("ChampyToo is free software. You can use, change and share it under the GNU General " &
      "Public License, version 3 or any later version."),
   tr("If something goes wrong, please report it here:"), address,
   tr("The next pages name those who made the original game.")].join(" > >")

func thankDevelopers(page: range[1 .. developerPages]; gameName: string): string =
  let paragraphs = case page
    of 1:
      @[tr("{game} was developed by Sports Interactive Ltd between September 1994 and September " &
           "1997, with all design and programming by Paul and Oliver Collyer.", game = gameName),
        tr("Research into almost 20,000 players and 2,500 teams worldwide was co-ordinated by " &
           "Mark Woodger."),
        tr("The main researchers were Steven De Wispelaere (Belgium), Jesper Krogsgaard " &
           "(Denmark), Christophe Romero (France), Ferhat Atabey (Germany), Arno Bakker " &
           "(Holland), Christian Scarpellini (Italy), Rune Berg (Norway), Francisco Leitão " &
           "(Portugal) and Ivan Abella Villar (Spain).")]
    of 2:
      @[tr"General research was undertaken by Graham Miles and James Elkington.",
        tr("Playtesting was done by Marc Vaughan, Hugh Barnett, Alex Deacon, Patrick McCarthy, " &
           "Kris Hall, Miles, Mind Compression Group, CM2 CIX Conference Members and the Eidos " &
           "Testing Team."),
        tr("The manual was written by Alex Deacon, and the installation program was written by " &
           "Marc Vaughan and Paul Norman.")]
  paragraphs.join(" > >")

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

func addButtons(page: var Page; shown, count: int) =
  ## The button to leave, and those to the pages before and after.
  let back = barButton(some(backTarget), @[tr("<< Back", context = "to the page before")], medium)
  let next = barButton(some(nextTarget), @[tr("Next >>", context = "to the page after")], medium)
  if shown == 1: page.addBar(bottomBar, [doneButton, next], buttonWeights[1 .. 2])
  elif shown == count: page.addBar(bottomBar, [back, doneButton], buttonWeights[0 .. 1])
  else: page.addBar(bottomBar, [back, doneButton, next], buttonWeights)
  page.letTurn(previous = if shown == 1: nextTarget else: backTarget,
               next = if shown == count: backTarget else: nextTarget)
  page.opening.screen = "Credits"

func creditsPage*(lettering: Lettering; game: Game; gameName: string; shown: int;
                  version = ""): Page =
  ## The page with the number `shown`, from 1.
  result = newPage(lettering, creditsPhoto)
  let count = countCreditsPages(version)
  let number = shown - (count - originalPages) ## of the original's, or 0
  let words = if number == 0: version.describeProgram
              elif number <= developerPages: number.thankDevelopers(gameName)
              else: ""
  result.addTitle(gameName)
  result.addSubtitle(if number == 0: tr"About ChampyToo"
                     elif words != "": tr"Development Team"
                     else: tr"Other Researchers")
  result.addShade(boxArea)
  if words != "": result.addParagraphs(textRow, words, style(large, silver))
  else: result.addResearchers(game, number - developerPages - 1)
  result.addButtons(shown, count)
