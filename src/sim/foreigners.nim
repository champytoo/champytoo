## Which players count as foreigners, for competitions that limit them.

import games, teams

func isForeigner*(game: Game; player: Player; team: ClubId): bool =
  ## Does the player count as a foreigner in this team? Never if he is from the European Union.
  let home = game.clubs[team].nation
  let nation = player.nation
  func isOneOf(nation: Option[ClubId]; nations: openArray[SpecialNation]): bool =
    for special in nations:
      if nation == game.specialNations[special]: return true
  if game.isNational(team) or game.clubs[nation.get].isInEuropeanUnion: false
  elif home.isOneOf([thePortuguese]):
    not nation.isOneOf([theAngolans, theBrazilians, theMozambicans])
  elif home.isOneOf([theEnglish, theScots]): not nation.isOneOf([theJamaicans])
  else: game.clubs[home.get].isInEuropeanUnion
