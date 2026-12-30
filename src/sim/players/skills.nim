## What a player can do at his age, in numbers from 1 to 20.
##
## The young do not reach all that the database says of them yet, and the old no longer: age sets a
## limit, a year or two earlier for some than for others.

import std/math
import ../players

type AgeLimit* = enum
  noLimit
  experienceLimit ## comes with the years
  bodyLimit ## grows and wanes
  speedLimit ## only wanes

const
  leastSkill* = 1
  mostSkill* = 20
  keeperYears* = 2 ## that goalkeepers last longer than others
  agingSpread = 5 ## players differ by as many years, half of them below 0
  grownUp = 25
  firstAge = 15 ## of the lists; before it the limit is the lowest
  byExperience = [1, 3, 6, 9, 12, 15, 18]
  byBody = [1, 4, 8, 12, 16, 20, 20, 20, 20, 20, 20, 20, 20, 20, 18, 16, 14, 13, 12, 11, 9, 6, 3, 2,
            1]

func extraYears*(player: Player): int = (if player.isGoalkeeper: keeperYears else: 0)

func onBadDay*(level: int): int = max(level - 50, 10)
  ## What somebody shows then of what he can do.

func ageLimit*(attribute: Attribute): AgeLimit =
  ## What kind of limit an attribute has.
  case attribute
  of adaptability, influence: experienceLimit
  of pace: speedLimit
  of stamina, strength: bodyLimit
  of aggression, bigOccasion, character, consistency, creativity, determination, dirtiness,
     dribbling, flair, heading, injuryProneness, offTheBall, passing, positioning, setPieces,
     shooting, tackling, technique: noLimit

func highestAt(limit: AgeLimit; age, earlyYears: int): int =
  ## The highest number that a kind of limit allows. A player ages `earlyYears` before others.
  let year = age + earlyYears - firstAge
  if limit == noLimit or limit == speedLimit and age < grownUp: mostSkill
  elif year < 0: leastSkill
  elif limit == experienceLimit: (if year < byExperience.len: byExperience[year] else: mostSkill)
  else: (if year < byBody.len: byBody[year] else: leastSkill)

func highestSkill*(player: Player; age: int; limit: AgeLimit): int =
  ## The highest number that a player can have now in what a kind of limit is for.
  limit.highestAt(age, floorMod(player.aging, agingSpread) - agingSpread div 2)

func skill*(player: Player; attribute: Attribute; age: int): int =
  ## What the player has of an attribute now.
  min(player.attributes[attribute], player.highestSkill(age, attribute.ageLimit))
