## What the player is told about draws besides the ties: who is seeded, who is in which group, and
## who may not take part.

import std/[options, sequtils]
import ../sim/[games, teams]
import display, languages, names, round_names, table_news, wording

const banned = english("Anderlecht are banned from European Competition for season 1998-9 after " &
  "being found guilty of paying a referee before the 1985 UEFA Cup Semi Final against " &
  "Nottingham Forest.")

func tellAboutSeed*(game: Game; id: CompetitionId; team: ClubId; level: int;
                    hasBye: bool): Option[Message] =
  ## What the player hears when a team is seeded, if it is one of a person or of a country that is
  ## played. Only countries are told how good they are thought to be.
  if not game.concernsPlayers(team): return
  let competition = game.competitions[id]
  let name = game.clubs[team].englishLongName
  var text = if competition.kind == international:
    tr("{team} have been seeded {place} in the draw for the {competition}.", team = name,
       place = spellOrdinal(level), competition = competition.name)
  else: tr("{team} have been seeded in the draw for the {competition}.", team = name,
           competition = competition.name)
  if hasBye: text.add " " & tr"They automatically receive a bye into the next round."
  some(Message(team: team, title: tr("{competition} Seeding", competition = competition.name),
               text: text))

func isGroupNews*(game: Game; id: CompetitionId; teams: openArray[ClubId]): bool =
  ## Is it worth telling who is in a group? In Britain all British teams are, and in the Champions
  ## League the clubs of all countries that are played.
  let isBritain = game.leagues[england].isPlayed or game.leagues[scotland].isPlayed
  let isForClubs = id == game.famous[championsLeague]
  for team in teams:
    if game.isLedByHuman(team) or isBritain and game.isBritish(team) or
        isBritain and isForClubs and game.isBritish(game.clubs[team].nation) or
        game.isPlayed(team) and (isForClubs or game.isNational(team)): return true
  false

func tellAboutGroup*(game: Game; id: CompetitionId; group: int; teams: seq[ClubId]): Message =
  let competition = game.competitions[id]
  let name = competition.groupNames.nameGroup(group)
  let list = teams.mapIt(game.clubs[it].englishLongName).joinNames
  Message(competition: some(id), title: tr("Group {group} Draw", group = name),
          text: tr("{teams} have been placed in Group {group} of the {round} draw.", teams = list,
                   group = name, round = game.nameRound(id, competition.currentRound, fullForm)))

func tellAboutBan*(team: ClubId): Message =
  Message(team: team, title: tr"European Ban", text: banned.tr)
