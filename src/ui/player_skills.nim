## The part of a player's page about what he can do.

import std/sequtils
import ../sim/games
import ../sim/players/skills
import ../sim/teams/[positions, squads]
import languages, levels, page

type
  Label = tuple[text: Text, attribute: Attribute]

const
  skillsArea = area(20, 170, 601, 186)
  rows = 11
  columnWeights = [3, 1, 3, 1]
  moodWeights = [3, 1, 2, 2] ## for the last rows at the right, where words need more room
  conditionWeights = [3, 1, 4, 0]
  formRow = 8
  conditionRow = 10
  missing = "-"
  bestOfBands = [5, 10, 15] ## the best skill of each color but the last one
  bandColors = [paleRed, orange, softYellow, green]
  badSkills = {injuryProneness} ## the less, the better

  # What makes a player, and a goalkeeper, each in the order of the alphabet.
  playerLabels: seq[Label] = @[
    (english"Adaptability", adaptability), (english"Aggression", aggression),
    (english"Creativity", creativity), (english"Determination", determination),
    (english"Dribbling", dribbling), (english"Flair", flair), (english"Heading", heading),
    (english"Influence", influence), (english"Injury proneness", injuryProneness),
    (english"Off the ball", offTheBall), (english"Pace", pace), (english"Passing", passing),
    (english"Positioning", positioning), (english"Set pieces", setPieces),
    (english"Shooting", shooting), (english"Stamina", stamina), (english"Strength", strength),
    (english"Tackling", tackling), (english"Technique", technique)]
  goalkeeperLabels: seq[Label] = @[
    (english"Adaptability", adaptability), (english"Aerial ability", heading),
    (english"Aggression", aggression), (english"Determination", determination),
    (english"Influence", influence), (english"Injury proneness", injuryProneness),
    (english"Passing", passing), (english"Positioning", positioning),
    (english"Rushing Out", pace), (english"Shot stopping", tackling), (english"Stamina", stamina),
    (english"Strength", strength), (english"Technique", technique)]
  unusedByGoalkeepers = [english"Creativity", english"Dribbling", english"Flair",
                         english"Off the ball", english"Set pieces", english"Shooting"]

func addPair(page: var Page; label, value: Area; name, text: string; color = silver;
             valueColor = gold) =
  page.addPanel(label)
  page.writeLeft(label, "  " & name, style(small, color).onShade)
  page.addPanel(value)
  page.writeCentered(value, [text], style(small, valueColor).onShade)

func colorOf(attribute: Attribute; skill: int): PaletteColor =
  ## From red for a poor skill to green for a good one.
  if skill == 0: return gold
  let quality = if attribute in badSkills: mostSkill + 1 - skill else: skill
  bandColors[bestOfBands.countIt(quality > it)]

func addSkills(page: var Page; player: Player; age: int; hasColors: bool) =
  ## The attributes, from the top left to the right.
  let isGoalkeeper = player.positions[goalkeeper] == ownPlace
  let labels = if isGoalkeeper: goalkeeperLabels else: playerLabels
  let lines = skillsArea.rows(rows)
  func places(number: int): (Area, Area) =
    let columns = lines[number mod rows].columns(columnWeights)
    if number < rows: (columns[0], columns[1]) else: (columns[2], columns[3])
  for i, label in labels:
    let (left, right) = places(i)
    let skill = player.skill(label.attribute, age)
    page.addPair(left, right, label.text.tr, if skill == 0: missing else: $skill,
                 valueColor = if hasColors: label.attribute.colorOf(skill) else: gold)
  if isGoalkeeper:
    for i, name in unusedByGoalkeepers:
      let (left, right) = places(labels.len + i)
      page.addPair(left, right, name.tr, missing, paleGray)

func addPlayerSkills*(page: var Page; player: Player; age: int; hidesWorstMood: bool;
                      hasColors = false) =
  ## What he can do at his age, and how he feels. The worst form or morale can have a dash for its
  ## name, as in the original.
  page.addSkills(player, age, hasColors)
  let lines = skillsArea.rows(rows)
  for i, (name, text, isWorst) in [
      (tr"Current Form", player.formLevel.describeForm, player.formLevel == 0),
      (tr"Morale", player.moraleLevel.describeMorale, player.morale == 0)]:
    let columns = lines[formRow + i].columns(moodWeights)
    page.addPair(columns[2], columns[3], name, if isWorst and hidesWorstMood: missing else: text)
  let last = lines[conditionRow].columns(conditionWeights)[2]
  page.addPanel(last)
  page.writeCentered(last, [if player.daysInjured != 0: tr"Currently injured"
                            else: tr("Physical condition {condition}%",
                                     condition = player.physicalCondition)],
                     style(small, gold).onShade)
