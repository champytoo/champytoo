## The page of a team's tactics: its formation, who takes set pieces, and the rules of the match.

import std/[options, sequtils, strutils]
import ../sim/games
import ../sim/competitions/competition_ranks
import ../sim/matches/matches
import ../sim/teams/lineups
import languages, names, page, page_parts, pitch, wording

# --- Appearances ---
# What the lists of those who play in a match have in common.

const
  mostShirts* = 16 ## that the lists have room for
  secondCardShift = 2 ## so that a red card after two yellow ones hides neither

func addCards*(page: var Page; appearance: Appearance; area: Area) =
  ## The cards that a player was shown.
  if appearance.yellowCards > 0: page.addBox(area, box(softYellow))
  if appearance.redCard > 0:
    let shift = if appearance.yellowCards == 2: secondCardShift else: 0
    page.addBox(area(area.x + shift, area.y + shift, area.width, area.height), box(brightRed))

func describeStatus(appearance: Appearance): string =
  ## When a player came or went, or nothing.
  case appearance.status
  of onBench, playing: ""
  of cameOn: tr("on {minute}", minute = appearance.minuteOn)
  of replaced: tr("sub {minute}", minute = appearance.minuteOff)
  of carriedOff, injured: tr("inj {minute}", minute = appearance.minuteOff)
  of sentOff: tr("off {minute}", minute = appearance.minuteOff)

func addStatus*(page: var Page; appearance: Appearance; area: Area) =
  ## When a player came or went, in small letters.
  page.writeCentered(area, [appearance.describeStatus],
                     style(tiny, if appearance.status == cameOn: gold else: paleGray))

func addRating*(page: var Page; appearance: Appearance; ratingArea, goalsArea: Area) =
  ## How good a player was so far, and how often he has scored.
  if appearance.rating > 0:
    page.writeCentered(ratingArea, [$appearance.rating], style(small, lightCyan))
  if appearance.goals > 0:
    page.writeCentered(goalsArea, [$appearance.goals], style(tiny, softYellow))

# --- Match rules ---
# The rules of a match in words.

const
  # What may be the case at the end, and what is done then.
  levelAfterNinety = english"If the scores are level after ninety minutes"
  aggregateLevelAfterNinety = english"If the aggregate scores are level after ninety minutes"
  stillLevel = english"If the scores are still level after extra time"
  sameAwayGoals = english"If both teams have the same away goals"
  allStillLevel =
    english"If the aggregate scores and away goals are still level after extra time"
  aggregateStillLevel = english"if the aggregrate scores are still level after extra time"
  replayed = english"the match will be replayed"
  onPenalties = english"the match will be decided on penalties"
  onAwayGoals = english"the match will be decided on away goals"
  inExtraTime = english"extra time will be played"
  inSuddenDeath = english"sudden death extra time will be played"
  newParagraph = " > >"

func describeSubstitutes(competition: Competition): string =
  let named = spell(competition.substitutes)
  if competition.substitutes == competition.mostSubstitutions:
    tr("A maximum of {number} substitutes may be named, all of which may be used during the match.",
       number = named)
  else:
    tr("A maximum of {number} substitutes may be named, {used} of which may be used during the " &
       "match.", number = named, used = spell(competition.mostSubstitutions))

func describeForeigners(game: Game; competition: Competition): string =
  ## How many of them a team may have.
  let number = spell(competition.foreigners)
  if competition.foreigners == anyForeigners:
    if game.hasForeignerRule:
      tr("There are no restrictions on the number of non-EC players that may be named in the " &
         "match day squad.")
    else: tr("There are no restrictions on the number of foreign players that may be named in " &
             "the match day squad.")
  elif game.hasForeignerRule:
    tr("A maximum of {number} non-EC players may be named in the match day squad.", number = number)
  else:
    tr("A maximum of {number} non-assimilated and {assimilated} assimilated foreign players may " &
       "be named in the match day squad.", number = number,
       assimilated = spell(competition.assimilated))

func describeSquad(game: Game; competition: Competition): string =
  ## How many substitutes and foreigners a team may have.
  result = competition.describeSubstitutes
  if competition.kind != international: result.add " " & game.describeForeigners(competition)

func describePoints(competition: Competition): string =
  ## The rules of a match that counts for a table.
  let points = spell(competition.pointsPerWin)
  if competition.countsDifference:
    tr("The match will be played over ninety minutes, with {points} points awarded for a win, " &
       "and one for a draw, and goal difference used to separate teams on equal points.",
       points = points)
  else:
    tr("The match will be played over ninety minutes, with {points} points awarded for a win, " &
       "and one for a draw, and goals scored used to separate teams on equal points.",
       points = points)

func describeDecider(game: Game; id: CompetitionId; number: int; level: Text): string =
  ## How a winner is found. `level` is what it takes to need more than ninety minutes.
  func joined(pairs: varargs[(Text, Text)]): string =
    result = ""
    for i, (condition, consequence) in pairs:
      if i > 0: result.add " "
      result.add tr("{condition}, {consequence}.", condition = condition.tr,
                    consequence = consequence.tr)
  case game.round(id, number).afterDraw
  of noDecider:
    if game.isInTable(id, number): game.competitions[id].describePoints
    else: tr"The match will be played over ninety minutes."
  of replay: joined((level, replayed))
  of penaltyShootout: joined((level, onPenalties))
  of extraTimeAndReplay: joined((level, inExtraTime), (stillLevel, replayed))
  of extraTimeAndPenalties: joined((level, inExtraTime), (stillLevel, onPenalties))
  of awayGoalsAndPenalties: joined((level, onAwayGoals), (sameAwayGoals, onPenalties))
  of awayGoalsAndExtraTime:
    joined((level, onAwayGoals), (sameAwayGoals, inExtraTime), (allStillLevel, onPenalties))
  of suddenDeath: joined((level, inSuddenDeath), (stillLevel, onPenalties))
  of extraTimeAndAwayGoals:
    joined((level, inExtraTime), (aggregateStillLevel, onAwayGoals), (sameAwayGoals, onPenalties))

func describeRules*(game: Game; id: CompetitionId; round: int): string =
  ## The rules of a match, and of the second leg if it is a first one.
  let hasLegs = game.round(id, round).leg in {firstLeg, secondLeg}
  let level = if hasLegs: aggregateLevelAfterNinety else: levelAfterNinety
  result = game.describeSquad(game.competitions[id]) & newParagraph
  var number = round
  if game.round(id, number).leg == firstLeg: result.add tr"This is a first leg match;" & " "
  result.add game.describeDecider(id, number, level)
  while game.round(id, number).leg == firstLeg:
    inc number
    result.add " >" & tr"For the second leg;" & " " & game.describeDecider(id, number, level)

# --- Tactics ---
# The page as a whole: the list of those with a shirt, the buttons, and the pitch.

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
    preset*: string ## the name of the one that the team plays in, or ""
    offersPresets*: bool ## which the original did not have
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
  presetsTarget* = 148

  styles* = [english"Passing Style", english"Direct Style", english"Long Ball Style"]
  titleArea = area(10, 5, 314, 50)
  choicesBar = area(10, 65, 315, 31) ## above the list; the pitch is beside both
  listArea = area(10, 100, 315, 341)
  columnWeights: array[Column, int] = [3, 1, 15, 3, 3, 3, 3, 4, 3, 1]

func listRow(number: int): Row =
  ## Where all about a shirt is in the list.
  let row = listArea.inside(listMargin).shiftedRows(mostShirts)[number - 1]
  result = default(Row)
  for column, area in row.columns(columnWeights): result[Column(column)] = area

func addShirt(page: var Page; tactics: Tactics; number: int; area: Area) =
  ## The box with the number of a shirt. During a match it is dragged to bring somebody on.
  let box = box(if number <= lineupSize: blue else: darkBlue)
  page.addTextBox(area, $number, style(small, cyan), box)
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
  page.addRating(appearance, row[ratingColumn], row[goalsColumn])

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

func describeStyle(style: int): string =
  if style in 1 .. styles.len: styles[style - 1].tr else: tr"Custom Style"

func addButtons(page: var Page; tactics: Tactics) =
  ## Those above the list, and those at the bottom.
  func forUs(number: int): Option[int] = (if tactics.isOurs: some(number) else: none(int))
  let top = choicesBar.columns(3)
  let formation = if tactics.preset != "": tactics.preset
                  elif tactics.formation.isNone: tr"Custom Formation"
                  else: allFormations[tactics.formation.get].name.trName
  page.addChoice(top[0], formation, forUs(formationTarget))
  page.addChoice(top[1], describeStyle(tactics.lineup.club.currentStyle), forUs(styleTarget))
  page.addButton(top[2], barButton(if tactics.nextMatch.isSome: some(rulesTarget) else: none(int),
                                   tr"Match Rules".inRows, tiny, silver))
  let undoButton = barButton(forUs(undoTarget), tr"Undo Changes".inRows, tiny)
  if tactics.offersPresets and tactics.isOurs:
    let presetsButton = barButton(some(presetsTarget), @[tr"Presets"], tiny)
    page.addBar(bottomBar, [doneButton, presetsButton, undoButton], [3, 1, 1])
  else: page.addBar(bottomBar, [doneButton, undoButton], [4, 1])

func tacticsPresetsTitle*(): string = tr"Tactics Presets"

func describe*(preset: TacticsPreset): string =
  ## Such as `4-4-2, Passing Style`.
  let formation = preset.places.countLines.mapIt($it).join("-")
  tr("{formation}, {style}", formation = formation, style = describeStyle(preset.style))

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
  # Only during a match a number can be chosen.
  result.opening.start = some(if tactics.lineup.appearances.isSome: shirtTarget else: nameTarget)
