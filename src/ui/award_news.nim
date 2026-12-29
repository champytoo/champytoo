## What a person is told when somebody of their club wins an award.

import std/options
import ../sim/games
import ../sim/competitions/awards
import display, languages, months, names

func describeWinner(game: Game; id: PlayerId; club: ClubId): string =
  ## A player, who may have left the club since.
  let player {.cursor.} = game.players[id]
  if player.club == some(club): player.fullName
  else: tr("The former {club} player {player}", club = game.clubs[club].englishShortName,
           player = player.fullName)

func europeanNews*(game: Game; id: PlayerId; club: ClubId): Message =
  ## Somebody is the footballer of the year in Europe. The club is where he won it.
  Message(team: club, title: game.players[id].fullName,
          text: tr("{player} has been named as the European player of the year for {season}.",
                   player = game.describeWinner(id, club), season = describeSeason(game.season)))

func playerNews*(game: Game; id: PlayerId; club: ClubId; award: PlayerAward): Message =
  let (player, season) = (game.describeWinner(id, club), describeSeason(game.season))
  let text = case award
    of byWriters:
      tr("{player} has been named as the Football Writers player of the year for {season}.",
         player = player, season = season)
    of byPlayers: tr("{player} has been named as the PFA player of the year for {season}.",
                     player = player, season = season)
    of toYoungPlayer:
      tr("{player} has been named as the PFA Young player of the year for {season}.",
         player = player, season = season)
  Message(team: club, title: game.players[id].fullName, text: text)

func managerNews*(game: Game; id: ManagerId; division: CompetitionId): Message =
  let manager = game.managers[id]
  Message(team: manager.club.get, title: manager.fullName,
          text: tr("{manager} has been named as {division} manager of the year for {season}.",
                   manager = manager.fullName, division = game.competitions[division].name,
                   season = describeSeason(game.season)))

func monthlyNews*(game: Game; id: ManagerId; division: CompetitionId): Message =
  let manager = game.managers[id]
  Message(team: manager.club.get, title: tr"Manager Of The Month",
          text: tr("{club} manager {manager} has been awarded the {division} Manager of the " &
                   "Month for {month}.", club = game.clubs[manager.club.get].englishShortName,
                   manager = manager.fullName, division = game.competitions[division].name,
                   month = monthName(game.today.get.month)))
