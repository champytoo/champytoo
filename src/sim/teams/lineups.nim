## Who plays where: a team's shirts, their places on the pitch, and set pieces. The places are
## explained in `formations.nim`.

import std/options
import ../[clubs, games]
import ../matches/matches
import formations
export formations

type
  Lineup* = object
    ## A team as it is picked for its next match or plays now.
    club*: Club
    shirtsInUse*: int ## the numbers from 1 to this one
    appearances*: Option[array[1 .. shirtCount, Appearance]] ## only during a match
  TacticsPreset* = object
    ## Where each shirt plays, and in which style, kept under a name to be used again.
    name*: string
    places*, runs*: array[1 .. shirtCount, int]
    style*: int

const
  usualPenaltyTaker = 9
  usualCornerTaker = 11
  usualFreeKickTaker = 8
  usualFormation* = ord(formationWith442)
  usualStyle* = passingStyle

func newLineup*(club: Club; substitutes: int;
                appearances: array[1 .. shirtCount, Appearance]): Lineup =
  ## The lineup of a club for a match with so many substitutes, if it has one today.
  result.club = club
  result.shirtsInUse = if club.matchPhase == noMatch: shirtCount else: lineupSize + substitutes
  if club.matchPhase == duringMatch: result.appearances = some(appearances)

func plays*(lineup: Lineup; number: int): bool =
  ## Is the wearer of this shirt in the team, or during a match still on the pitch?
  if lineup.club.shirts[number].wearer.isNone: false
  elif lineup.appearances.isSome: lineup.appearances.get[number].isOnPitch
  else: number <= lineupSize

iterator playing*(lineup: Lineup): int =
  ## The shirts of those who play.
  for number in 1 .. lineup.shirtsInUse:
    if lineup.plays(number): yield number

func findAt(lineup: Lineup; place: int): Option[int] =
  ## The first shirt of somebody who plays at a place.
  for number in lineup.playing:
    if lineup.club.shirts[number].place == place: return some(number)
  none(int)

func hasSomeoneAt*(lineup: Lineup; place: int): bool = lineup.findAt(place).isSome

func hasPlace(formation: Formation; place: int): bool = place in formation.places[1 .. lineupSize]

func matches(lineup: Lineup; formation: Formation): bool =
  ## Is everybody at a place of the formation?
  for number in lineup.playing:
    if not formation.hasPlace(lineup.club.shirts[number].place): return false
  true

func findFormation*(lineup: Lineup): Option[int] =
  ## The index of the formation that the team plays in, or none if it is one of its own.
  for i, formation in allFormations:
    if lineup.matches(formation): return some(int(i))
  none(int)

func swapPlaces*(club: var Club; number, other: int) =
  ## Let two players exchange their places, and where they run to.
  swap(club.shirts[number].place, club.shirts[other].place)
  swap(club.shirts[number].run, club.shirts[other].run)

func fillPlaces(lineup: var Lineup) =
  ## Give the places of those of the first eleven who are off the pitch to those who came on.
  var next = lineupSize + 1
  for number in 1 .. lineupSize:
    if not lineup.plays(number):
      while next <= lineup.shirtsInUse and not lineup.plays(next): inc next
      if next <= lineup.shirtsInUse: lineup.club.swapPlaces(number, next)
      inc next

func canKeepGoal(lineup: Lineup; number: int; players: List[PlayerId, Player]): bool =
  players[lineup.club.shirts[number].wearer.get].canKeepGoal

func putGoalkeeperInGoal(lineup: var Lineup; players: List[PlayerId, Player]) =
  ## If somebody else is in goal, exchange him with the first who can keep it.
  let inGoal = lineup.findAt(goalPlace)
  if inGoal.isNone or lineup.canKeepGoal(inGoal.get, players): return
  for number in 1 .. lineup.shirtsInUse:
    if lineup.plays(number) and lineup.canKeepGoal(number, players):
      lineup.club.swapPlaces(inGoal.get, number)
      return

func givePlaces(club: var Club; places, runs: array[1 .. shirtCount, int]) =
  for number, shirt in club.shirts.mpairs:
    shirt.place = places[number]
    shirt.run = runs[number]

func takeFormation*(club: var Club; index: int) =
  ## Give each shirt its place in a formation.
  club.givePlaces(allFormations[index].places, allFormations[index].runs)
  club.currentFormation = index

func placeThosePlaying(lineup: var Lineup; players: List[PlayerId, Player]) =
  ## During a match, give the places of a new formation to those who play.
  if lineup.appearances.isSome:
    lineup.fillPlaces
    lineup.putGoalkeeperInGoal(players)

func useFormation*(lineup: var Lineup; index: int; players: List[PlayerId, Player]) =
  ## Let the team play in a formation.
  lineup.club.takeFormation(index)
  lineup.placeThosePlaying(players)

# --- Presets ---

func toPreset*(lineup: Lineup; name: string): TacticsPreset =
  ## How the team plays now. During a match the first eleven get back the places of those who came
  ## on for them, as they will play again next time.
  var lineup = lineup
  if lineup.appearances.isSome: lineup.fillPlaces
  result = TacticsPreset(name: name, style: lineup.club.currentStyle)
  for number, shirt in lineup.club.shirts:
    result.places[number] = shirt.place
    result.runs[number] = shirt.run

func usePreset*(lineup: var Lineup; preset: TacticsPreset; players: List[PlayerId, Player]) =
  ## Let the team play as in a preset.
  lineup.club.givePlaces(preset.places, preset.runs)
  lineup.club.currentStyle = preset.style
  lineup.placeThosePlaying(players)

func isPlacedAs*(lineup: Lineup; preset: TacticsPreset): bool =
  ## Does everybody have a place of the first eleven in this preset, and run where it says?
  for number, shirt in lineup.club.shirts:
    let isIn = if lineup.appearances.isSome: lineup.plays(number) else: number <= lineupSize
    if isIn:
      let place = preset.places.find(shirt.place) + 1
      if place notin 1 .. lineupSize or preset.runs[place] != shirt.run: return false
  true

# --- Changes ---

func takeLineup*(club: var Club; other: Club) =
  ## Let the club play as this earlier version of it: the same players at the same places.
  club.shirts = other.shirts
  club.currentFormation = other.currentFormation
  club.currentStyle = other.currentStyle
  club.captain = other.captain
  club.isCaptainChosen = other.isCaptainChosen
  club.corners = other.corners
  club.penalties = other.penalties
  club.nextPenalties = other.nextPenalties
  club.freeKicks = other.freeKicks

func emptyShirts*(club: var Club) =
  ## Take back all shirts, and who was captain.
  for shirt in club.shirts.mitems: shirt.wearer = none(PlayerId)
  club.captain = 1
  club.isCaptainChosen = false

func forgetTactics*(club: var Club) =
  ## Let a team play in the usual way, until somebody chooses another one and who is in it.
  club.takeFormation(usualFormation)
  club.emptyShirts
  club.currentStyle = usualStyle

func movePlayer*(lineup: var Lineup; number, place: int) =
  ## Put a player at another place. Whoever has it already gets his.
  if lineup.club.shirts[number].place == place: return
  for other in 1 .. shirtCount:
    if lineup.club.shirts[other].place == place:
      swap(lineup.club.shirts[number].place, lineup.club.shirts[other].place)
      if other <= lineup.shirtsInUse and lineup.plays(other):
        swap(lineup.club.shirts[number].run, lineup.club.shirts[other].run)
      else: lineup.club.shirts[number].run = place
      return
  lineup.club.shirts[number].place = place
  lineup.club.shirts[number].run = place

func isShirt(number: int): bool = number in 1 .. shirtCount

func nameTakers*(club: var Club; isShootout: bool) =
  ## Fill in who takes set pieces where nobody is named, and for a shootout the next four too.
  if not club.penalties.isShirt: club.penalties = usualPenaltyTaker
  if isShootout:
    for i, number in club.nextPenalties.mpairs:
      if not number.isShirt:
        number = if club.penalties == i + 2: usualCornerTaker else: i + 2
  if not club.corners.isShirt: club.corners = usualCornerTaker
  if not club.freeKicks.isShirt: club.freeKicks = usualFreeKickTaker

func penaltyTakers*(club: Club; isShootout: bool): seq[int] =
  ## The shirts of those who take penalties, in order: one, or five for a shootout.
  result = @[club.penalties]
  if isShootout: result.add club.nextPenalties

func changePenaltyTaker*(club: var Club; number, other: int; isShootout: bool) =
  ## Let another player take the penalty of this one; if he has one himself they exchange them.
  var takers = club.penaltyTakers(isShootout)
  let (first, second) = (takers.find(number), takers.find(other))
  if first >= 0: takers[first] = other
  if second >= 0: takers[second] = number
  club.penalties = takers[0]
  for i in 1 ..< takers.len: club.nextPenalties[i - 1] = takers[i]
