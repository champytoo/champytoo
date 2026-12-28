## What the scouts of a club say of players.

import std/options
import ../[bugs, random, teams]
import ../players/skills
import market, search

type Report = object
  ## What a scout thinks he has seen.
  ability, potential: int

func isInHisArea(market: Market; club: ClubId; scout: int; player: Player): bool =
  ## Does the scout look at the country where the player is? The first three stay at home, the
  ## fourth looks at Europe, and the last at the rest of the world.
  let place = market.countryOfPlay(player)
  let home = if market.club(club).isNational: some(club) else: market[club].country
  if some(place) == home or
      market.game.isBritish(some(place)) and market.game.isBritish(home):
    scout <= 2
  elif market.club(place).continent == some(europe): scout == 3
  else: scout == 4

func watch(scout: Scout; player: Player): Report =
  ## What he sees. The mistakes are always the same for the same player, and good scouts make less.
  let luck = (2 * scout.personality + player.aging) mod 100
  let otherLuck = (2 * player.aging + scout.personality) mod 100
  result = Report(ability: player.ability, potential: player.potential)
  if luck > (50 * scout.skill + 900) div 19 and luck > player.reputation:
    let believed = (player.ability * luck + player.reputation * (100 - luck)) div 100
    result.ability = clamp(believed + otherLuck - 50, 1, 200)
  if otherLuck > (65 * scout.skill + 125) div 19:
    result.potential = min(200, max(result.ability, player.potential + luck - 50))

func rate(market: Market; club: ClubId; player: Player; report: Report): int =
  ## How good a player will be for the club, by what a scout has seen of him.
  const poor = 50
  let age = market.age(player)
  let share = max(10, 206 - 20 * age div 3)
  result = (report.ability * (100 - share) + report.potential * share) div 100
  if market.game.isFromElsewhere(club, player, strangersAtHome in market.kept):
    result -= 40 - player.skill(adaptability, age) - player.skill(influence, age)
  let steady = player.attributes[consistency]
  result = (result * steady + (result - poor) * (20 - steady)) div 20

func askScout*(market: Market; club: ClubId; scout: int; id: PlayerId): Option[Advice] =
  ## What a scout of a club, from 0, says of a player. He is silent about those who are not for this
  ## club: too bad, or too good to be true.
  const greatestGap = 50
  template player: untyped = market.game.players[id]
  if not market.isInHisArea(club, scout, player): return none(Advice)
  let rating = market.rate(club, player, market.club(club).scouts[scout].watch(player))
  let standing = market[club].standing
  if abs(rating - market[club].fairStanding) > greatestGap: none(Advice)
  elif rating >= 8 * standing div 15 + 70: some(highlyRecommended)
  elif rating >= 2 * standing div 3 + 40: some(recommended)
  else: none(Advice)

func findScout*(random: var Random): Scout =
  ## Another one. He is as good as chance will have it.
  const bestScout = 20
  let skill = 1 + random.below(bestScout)
  Scout(skill: skill, personality: random.below(personalities))
