## What a person is told when somebody of their club wins an award.

import std/options
import ../sim/games
import ../sim/competitions/awards
import display, months, names

const awardNames: array[PlayerAward, string] = ["Football Writers", "PFA", "PFA Young"]

func bestPlayerNews(game: Game; id: PlayerId; club: ClubId; award: string): Message =
  let player {.cursor.} = game.players[id]
  let subject = if player.club == some(club): player.fullName
                else: "The former " & game.clubs[club].englishShortName & " player " &
                      player.fullName
  Message(team: club, title: player.fullName,
          text: subject & " has been named as the " & award & " player of the year for " &
                describeSeason(game.season) & ".")

func europeanNews*(game: Game; id: PlayerId; club: ClubId): Message =
  ## Somebody is the footballer of the year in Europe. The club is where he won it.
  game.bestPlayerNews(id, club, "European")

func playerNews*(game: Game; id: PlayerId; club: ClubId; award: PlayerAward): Message =
  game.bestPlayerNews(id, club, awardNames[award])

func managerNews*(game: Game; id: ManagerId; division: CompetitionId): Message =
  let manager = game.managers[id]
  Message(team: manager.club.get, title: manager.fullName,
          text: manager.fullName & " has been named as " & game.competitions[division].name &
                " manager of the year for " & describeSeason(game.season) & ".")

func monthlyNews*(game: Game; id: ManagerId; division: CompetitionId): Message =
  let manager = game.managers[id]
  Message(team: manager.club.get, title: "Manager Of The Month",
          text: game.clubs[manager.club.get].englishShortName & " manager " & manager.fullName &
                " has been awarded the " & game.competitions[division].name &
                " Manager of the Month for " & monthNames[game.today.get.month - 1] & ".")
