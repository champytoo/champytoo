## Let the player choose how much of each skill a search is for.

import ../../sim/players/skills
import ../../sim/transfers/search_criteria
import ../../ui/[bars, display, skill_limits]
import scouting

proc chooseSkillLimits*(display: Display; scouting: Scouting; limits: var SkillLimits) =
  ## Show the page until the player leaves it.
  var number = resetTarget
  while number != doneTarget:
    display.show(skillLimitsPage(display.lettering, scouting.game, scouting.team, limits))
    number = display.ask
    while number notin [doneTarget, resetTarget]:
      let change = findChange(number)
      let limit = limits[change.skill][change.limit] + change.step
      if limit in leastSkill .. mostSkill:
        limits[change.skill][change.limit] = limit
        display.change(changedLimit(display.lettering, change, limits))
      number = display.ask
    if number == resetTarget: limits = anySkills()
