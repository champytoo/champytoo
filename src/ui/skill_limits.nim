## How much of each skill a search is for.

import std/options
import ../sim/[games, search_criteria]
import bars, page

type
  LimitChange* = object
    ## What a button does to the limits.
    skill*: Attribute
    limit*: Limit
    step*: int

const
  resetTarget* = 0
  firstLimitTarget = 1 ## of four in each row: less and more for the least, and for the most
  buttonsPerRow = 4
  resetArea = area(0, 57, 101, 21)
  listArea = area(10, 90, 621, 351)
  headWeights = [8, 6, 6]
  rowWeights = [8, 1, 4, 1, 1, 4, 1]
  buttonColumns = [1, 3, 4, 6]
  buttonSigns = ["-", "+", "-", "+"]
  numberColumns: array[Limit, int] = [2, 5]

func title(skill: Attribute): string =
  case skill
  of adaptability: "Adaptability"
  of aggression: "Aggression"
  of bigOccasion: "Big Occasion"
  of character: "Character"
  of consistency: "Consistency"
  of creativity: "Creativity"
  of determination: "Determination"
  of dirtiness: "Dirtiness"
  of dribbling: "Dribbling"
  of flair: "Flair"
  of heading: "Heading/Aerial Ability"
  of influence: "Influence"
  of injuryProneness: "Injury Proneness"
  of offTheBall: "Off The Ball"
  of pace: "Pace/Rushing Out"
  of passing: "Passing"
  of positioning: "Positioning"
  of setPieces: "Set Pieces"
  of shooting: "Shooting"
  of stamina: "Stamina"
  of strength: "Strength"
  of tackling: "Tackling/Shot Stopping"
  of technique: "Technique"

func rowAreas(row: int; weights: openArray[int]): seq[Area] =
  ## The areas in a row of the list; the one with the number 0 has the heads.
  listArea.rows(searchedSkills.len + 1)[row].columns(weights)

func addPanel(page: var Page; area: Area) =
  ## A dim area with a little room to the next one.
  page.addShade(area(area.x, area.y, area.width - 1, area.height - 1))

func addNumber(page: var Page; place: int; limit: Limit; limits: SkillLimits; isNew: bool) =
  ## One limit of the skill at a place of the list. It is `isNew` on a page that is there already.
  let area = rowAreas(place + 1, rowWeights)[numberColumns[limit]]
  let kept = 2 * place + ord(limit)
  let plain = style(small, silver)
  if isNew: page.putBack(area, kept)
  else:
    page.addPanel(area)
    page.keep(area, kept)
  page.writeCentered(area, [$limits[searchedSkills[place]][limit]],
                     if isNew: plain else: plain.onShade)

func addSkill(page: var Page; place: int; limits: SkillLimits) =
  ## The row of a skill, with the buttons to change its limits.
  let areas = rowAreas(place + 1, rowWeights)
  page.addPanel(areas[0])
  page.writeLeft(areas[0], "  " & searchedSkills[place].title, style(small, gold).onShade)
  for i, column in buttonColumns:
    page.addButton(areas[column], [buttonSigns[i]],
                   some(firstLimitTarget + buttonsPerRow * place + i), style(small, cyan),
                   box(darkBlue))
  for limit in Limit: page.addNumber(place, limit, limits, isNew = false)

func skillLimitsPage*(lettering: Lettering; game: Game; team: ClubId; limits: SkillLimits): Page =
  ## The whole page, for the search of a team.
  result = newPage(lettering)
  template club: untyped = game.clubs[team]
  result.addTitle(club.englishShortName & " Search Attributes", club.homeColors)
  result.addDate(game.weekday, game.today.get)
  result.addBar(resetArea, [barButton(some(resetTarget), @["Reset"], tiny)])
  let heads = rowAreas(0, headWeights)
  result.addPanel(heads[0])
  for i, text in ["Minimum Value", "Maximum Value"]:
    result.addButton(heads[i + 1], [text], none(int), style(tiny, silver), box(gray))
  for place in 0 .. searchedSkills.high: result.addSkill(place, limits)
  result.addDone

func findChange*(number: int): LimitChange =
  ## What the button with this number changes.
  let button = (number - firstLimitTarget) mod buttonsPerRow
  LimitChange(skill: searchedSkills[(number - firstLimitTarget) div buttonsPerRow],
              limit: if button < 2: least else: most, step: if button mod 2 == 0: -1 else: 1)

func changedLimit*(lettering: Lettering; change: LimitChange; limits: SkillLimits): Page =
  ## Only the number that was changed.
  result = newPage(lettering)
  result.addNumber(searchedSkills.find(change.skill), change.limit, limits, isNew = true)
