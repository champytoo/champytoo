## How a person who leads a country calls up a player, or lets him go again.

import std/options
import ../[games, random]
import ../teams/[squad_changes, squads]
import gatherings, national_squads

type CallUpAnswer* = enum
  ## What the association says about one more player.
  canCallUp, squadIsFull, isTooLate

func mostPlayers*(task: SquadTask): int =
  ## While there is no match to name the squad for, it is as large as that of a club.
  if task == noMatches: fullSquad else: mostNamed

func answerCallUp*(club: Club; task: SquadTask): CallUpAnswer =
  ## May a person call up somebody for this national team? Once a squad is named, only for those who
  ## have withdrawn.
  let isOpen = case task
    of SquadTask.leaveSquad: false
    of SquadTask.replaceMissing: club.missing > 0
    of nameSquad, waitForMatches, noMatches: true
  if not isOpen: isTooLate
  elif club.squadSize >= task.mostPlayers: squadIsFull
  else: canCallUp

func isInSquad*(club: Club; id: PlayerId): bool =
  for player in club.squadPlayers:
    if player == id: return true
  false

func callUpByHand*(game: var Game; id: PlayerId; task: SquadTask; youngTeam: Option[ClubId];
                   random: var Random) =
  ## The squad of the players under 21 loses him, if he was there.
  template player: untyped = game.players[id]
  let team = player.nation.get
  game.enterSquad(team, id)
  if player.callUp == inUnder21Team and youngTeam.isSome:
    game.clubs[youngTeam.get].takeOffShirt(id)
    game.clubs[youngTeam.get].leaveSquad(id)
    inc game.clubs[youngTeam.get].missing
  player.callUp = inNationalTeam
  if task == SquadTask.replaceMissing:
    game.please(id, usualPleasure, random)
    dec game.clubs[team].missing

func withdraw*(game: var Game; id: PlayerId; task: SquadTask) =
  ## Let him go. Somebody else may come for him if he is injured.
  template player: untyped = game.players[id]
  template team: untyped = game.clubs[player.nation.get]
  team.takeOffShirt(id)
  team.leaveSquad(id)
  if task == SquadTask.replaceMissing and player.daysInjured != 0:
    player.callUp = sentHomeInjured
    inc team.missing
