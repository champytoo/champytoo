## Which players count as foreigners, for competitions that limit them.

import ../[games, teams]

func isOneOf(game: Game; nation: Option[ClubId]; nations: openArray[SpecialNation]): bool =
  for special in nations:
    if nation == game.specialNations[special]: return true
  false

func isForeigner*(game: Game; player: Player; team: ClubId): bool =
  ## Does the player count as a foreigner in this team? Never if he is from the European Union.
  let home = game.clubs[team].nation
  let nation = player.nation
  if game.isNational(team) or game.clubs[nation.get].isInEuropeanUnion: false
  elif game.isOneOf(home, [thePortuguese]):
    not game.isOneOf(nation, [theAngolans, theBrazilians, theMozambicans])
  elif game.isOneOf(home, [theEnglish, theScots]): not game.isOneOf(nation, [theJamaicans])
  else: home.isSome and game.clubs[home.get].isInEuropeanUnion
