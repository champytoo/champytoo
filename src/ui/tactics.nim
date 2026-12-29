## The page of a team's tactics: its formation, who takes set pieces, and the pitch.

import std/options
import ../sim/games
import ../sim/matches/matches
import ../sim/teams/lineups
import appearances, bars, languages, names, page, pitch

type
  Tactics* = object
    ## What the page shows besides the game itself.
    team*: ClubId
    side*: MatchSide ## of the match, if there is one
    isOurs*: bool ## led by the player, who may change everything
    isShootout*: bool ## five players are named for penalties
    lineup*: Lineup
    match*: Match
    formation*: Option[int] ## none if the team plays in one of its own
    nextMatch*: Option[Fixture]
  Duty* = enum
    ## What a mark behind a name stands for.
    captaincy, penalties, corners, freeKicks
  Column = enum
    ## The parts of a row of the list.
    shirtColumn, cardsColumn, nameColumn, captaincyColumn, penaltiesColumn, cornersColumn,
    freeKicksColumn, statusColumn, ratingColumn, goalsColumn
  Row = array[Column, Area]

const
  # The first target for each shirt, and for each place on the pitch.
  shirtTarget* = 0
  nameTarget* = 16
  placeTarget* = 48
  playerTarget* = 79
  dutyTargets*: array[Duty, int] = [32, 100, 116, 132]
  dutyColumns: array[Duty, Column] = [
    captaincyColumn, penaltiesColumn, cornersColumn, freeKicksColumn]
  # The buttons.
  formationTarget* = 95
  styleTarget* = 96
  rulesTarget* = 97
  undoTarget* = 98

  styles* = [english"Passing Style", english"Direct Style", english"Long Ball Style"]
  titleArea = area(10, 5, 314, 50)
  topBar = area(10, 65, 315, 31)
  bottomWeights = [4, 1]
  listArea = area(10, 100, 315, 341)
  listMargin = 2
  listRows = 17 ## half of one is free above the list, and half below
  columnWeights: array[Column, int] = [3, 1, 15, 3, 3, 3, 3, 4, 3, 1]

func listRow(number: int): Row =
  ## Where all about a shirt is in the list.
  let across = listArea.inside(listMargin).across.split(columnWeights)
  let down = listArea.inside(listMargin).down.split(listRows)
  let y = down[number - 1].start + down[0].size div 2
  result = default(Row)
  for column, area in result.mpairs:
    area = area(across[ord(column)], Stretch(start: y, size: down[number - 1].size))

func addShirt(page: var Page; tactics: Tactics; number: int; area: Area) =
  ## The box with the number of a shirt. During a match it is dragged to bring somebody on.
  let box = box(if number <= lineupSize: blue else: darkBlue)
  page.addButton(area, [$number], none(int), style(small, cyan), box)
  let isWorn = tactics.lineup.club.shirts[number].wearer.isSome
  if tactics.isOurs and tactics.lineup.appearances.isSome and isWorn:
    page.targets.add Target(number: shirtTarget + number - 1, area: area, box: some(box),
                            isDraggable: true)

func addName(page: var Page; game: Game; tactics: Tactics; number: int; area: Area) =
  ## The name of a player, which leads to his page. The man of the match has a color of his own.
  template match: untyped = tactics.match
  let player = tactics.lineup.club.shirts[number].wearer.get
  let isBest = tactics.lineup.appearances.isSome and match.bestTeam == some(tactics.team) and
    match.bestShirt == number
  let color = if isBest: lightCyan elif tactics.lineup.plays(number): silver else: paleGray
  page.addTarget(nameTarget + number - 1, area, player = some(player))
  page.writeLeft(area, " " & game.players[player].fullName, style(small, color))

func describeDuty(club: Club; duty: Duty; number: int; isShootout: bool): string =
  ## The mark of a player who has a duty, or nothing.
  case duty
  of captaincy: (if club.captain == number: tr("cpt", context = "the captain") else: "")
  of corners: (if club.corners == number: tr("cnr", context = "he takes corners") else: "")
  of freeKicks:
    if club.freeKicks == number: tr("dfk", context = "he takes direct free kicks") else: ""
  of penalties:
    var mark = ""
    for i, taker in club.penaltyTakers(isShootout):
      if taker == number:
        mark = if isShootout: tr("pn{place}", context = "he takes a penalty of a shootout",
                                 place = i + 1)
               else: tr("pen", context = "he takes penalties")
    mark # the last one, if he is named twice

func addDuties(page: var Page; tactics: Tactics; number: int; row: Row) =
  ## Which set pieces a player takes. Each mark can be dragged to anybody who plays.
  for duty in Duty:
    let area = row[dutyColumns[duty]]
    let mark = tactics.lineup.club.describeDuty(duty, number, tactics.isShootout)
    if tactics.isOurs and (mark != "" or tactics.lineup.plays(number)):
      page.targets.add Target(number: dutyTargets[duty] + number - 1, area: area,
                              isDraggable: true, isResting: mark == "")
    page.writeCentered(area, [mark], style(tiny, gold))

func addAppearance(page: var Page; appearance: Appearance; row: Row) =
  ## What a player did in the match so far.
  page.addCards(appearance, row[cardsColumn])
  page.addStatus(appearance, row[statusColumn])
  if appearance.rating > 0:
    page.writeCentered(row[ratingColumn], [$appearance.rating], style(small, lightCyan))
  if appearance.goals > 0:
    page.writeCentered(row[goalsColumn], [$appearance.goals], style(tiny, softYellow))

func addList(page: var Page; game: Game; tactics: Tactics) =
  ## Everybody who has a shirt.
  template lineup: untyped = tactics.lineup
  page.addShade(listArea)
  for number in 1 .. lineup.shirtsInUse:
    let row = listRow(number)
    page.addShirt(tactics, number, row[shirtColumn])
    if lineup.club.shirts[number].wearer.isSome:
      if lineup.appearances.isSome: page.addAppearance(lineup.appearances.get[number], row)
      page.addName(game, tactics, number, row[nameColumn])
      page.addDuties(tactics, number, row)

func addChoice(page: var Page; area: Area; text: string; number: Option[int]) =
  ## A button that goes through several choices. Without a number it only shows the one that is
  ## made.
  page.addButton(area, text.inRows, number, style(tiny, white), box(gray))
  if number.isSome: page.addArrows(area, gray)

func addButtons(page: var Page; tactics: Tactics) =
  ## Those above the list, and those at the bottom.
  func forUs(number: int): Option[int] = (if tactics.isOurs: some(number) else: none(int))
  let style = tactics.lineup.club.currentStyle
  let top = topBar.columns(3)
  let formation = if tactics.formation.isNone: tr"Custom Formation"
                  else: allFormations[tactics.formation.get].name.trName
  page.addChoice(top[0], formation, forUs(formationTarget))
  page.addChoice(top[1], if style in 1 .. styles.len: styles[style - 1].tr else: tr"Custom Style",
                 forUs(styleTarget))
  page.addButton(top[2], barButton(if tactics.nextMatch.isSome: some(rulesTarget) else: none(int),
                                   tr"Match Rules".inRows, tiny, silver))
  page.addBar(bottomBar, [doneButton, barButton(forUs(undoTarget), tr"Undo Changes".inRows, tiny)],
              bottomWeights)

func titleColors(tactics: Tactics): Colors =
  ## Those that the team wears in the match, or else its own.
  if tactics.lineup.appearances.isSome: tactics.match.teams[tactics.side].colors
  else: tactics.lineup.club.homeColors

func tacticsPage*(lettering: Lettering; game: Game; tactics: Tactics): Page =
  ## The whole page.
  result = newPage(lettering)
  result.addTitle(tactics.lineup.club.englishShortName, tactics.titleColors, titleArea)
  result.addButtons(tactics)
  result.addList(game, tactics)
  let targets = PitchTargets(place: placeTarget, player: playerTarget)
  result.addPitch(game, tactics.lineup,
                  if tactics.isOurs: some(targets) else: none(PitchTargets))
