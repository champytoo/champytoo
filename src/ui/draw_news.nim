## What the player is told about draws besides the ties: who is seeded, who is in which group, and
## who may not take part.

import std/[options, sequtils, strutils]
import ../sim/[games, teams]
import display, names, round_names, table_news, wording

const
  seeded = "$# have been seeded $#in the draw for the $#."
  bye = " They automatically receive a bye into the next round."
  placed = "$# have been placed in Group $# of the $# draw."
  banned = "Anderlecht are banned from European Competition for season 1998-9 after being found " &
    "guilty of paying a referee before the 1985 UEFA Cup Semi Final against Nottingham Forest."

func tellAboutSeed*(game: Game; id: CompetitionId; team: ClubId; level: int;
                    hasBye: bool): Option[Message] =
  ## What the player hears when a team is seeded, if it is one of a person or of a country that is
  ## played. Only countries are told how good they are thought to be.
  if not game.concernsPlayers(team): return
  let competition = game.competitions[id]
  let order = if competition.kind == international: spellOrdinal(level) & " " else: ""
  let text = seeded % [game.clubs[team].englishLongName, order, competition.name]
  some(Message(team: team, title: competition.name & " Seeding",
               text: if hasBye: text & bye else: text))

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
  Message(competition: some(id), title: "Group $# Draw" % name,
          text: placed % [list, name, game.nameRound(id, competition.currentRound, fullForm)])

func tellAboutBan*(team: ClubId): Message =
  Message(team: team, title: "European Ban", text: banned)
