## What boards of clubs and associations of countries say about managers.

import std/strutils
import ../sim/[games, teams]
import ../sim/managers/[boards, job_market]
import display, money, names

const
  association = "The Football Association"
  improvement = " Things must improve."
  praise = " Keep up the good work !"
  (worst, best) = (3000, 7000) ## when that is said

func describeBoard(game: Game; team: ClubId): string =
  if game.isNational(team): association
  else: "The $1 directors" % game.clubs[team].englishLongName

func describeMood(security: int): string =
  const moods = [(2500, "very disappointed"), (3500, "disappointed"), (5000, "less than satisfied"),
                 (6500, "satisfied"), (7500, "pleased"), (8500, "very pleased")]
  for (limit, mood) in moods:
    if security < limit: return mood
  "delighted"

func describeFunds(finances: Finances): tuple[words: string; isBad: bool] =
  let (funds, comfortable) = (finances.funds, finances.comfortable)
  if funds >= comfortable * 2: ("is excellent.", false)
  elif funds >= comfortable: ("is good.", false)
  elif funds >= comfortable * 0.5: ("is ok.", false)
  elif funds >= comfortable * 0.25: ("could be better.", true)
  elif funds >= finances.mostDebt: ("is precarious.", true)
  else: ("is poor. You are urged to sell players or cut the wage bill.", true)

func describe(finances: Finances): string =
  let (words, isBad) = finances.describeFunds
  let profit = finances.lastProfit
  result = " Our current financial position " & words
  if profit != 0:
    let isSurprise = if isBad: profit > 0 else: profit < 0
    result.add " $1 the last month we made a $2 of $3." % [
      (if isSurprise: "However in" else: "In"), (if profit > 0: "profit" else: "loss"),
      describeMoney(abs(profit))]

func tellOpinion*(game: Game; team: ClubId; finances: Finances; overflows = false): Message =
  ## What a board thinks of its manager, and of the money of the club.
  let security = game.security(team, overflows)
  let comment = if security <= worst: improvement elif security >= best: praise else: ""
  Message(team: team, title: "Overall Performance",
          text: "$1 are $2 with your overall performance as manager.$3$4" % [
            game.describeBoard(team), security.describeMood, comment,
            (if game.isNational(team): "" else: finances.describe)])

func tellParting*(game: Game; team: ClubId; hasResigned: bool): Message =
  ## A team parts with its manager.
  let club = game.clubs[team]
  let name = game.managers[club.manager.get].fullName
  let news = if game.isLedByHuman(team):
    "After $1 meeting, it has been decided to terminate your $2 manager's contract with " &
      "immediate effect."
  else: "$3 has $4 as manager of $2."
  let meeting = if game.isNational(team): "a Football Association" else: "an emergency board"
  Message(team: team, title: name & (if hasResigned: " Resigns" else: " Sacked"),
          text: (news & " $5 are now looking for a new manager.") % [
            meeting, club.englishLongName, name,
            (if hasResigned: "resigned" else: "been sacked"), club.englishShortName])

func tellDoubts*(game: Game; team: ClubId): Message =
  ## A board thinks about parting with its manager.
  let club = game.clubs[team]
  let name = game.managers[club.manager.get].fullName
  let words = if not game.isNational(team): "your position as manager."
              elif game.isLedByHuman(team): "your position as $1 manager." % club.englishLongName
              else: "the position of $1 as $2 manager." % [name, club.englishLongName]
  Message(team: team, title: name & " To Go ?",
          text: game.describeBoard(team) & " are considering " & words)

func tellAppointment*(game: Game; team: ClubId; id: ManagerId; former: Option[ClubId];
                      keepsDirectors = false): Message =
  ## A team has a new manager, whom another one may have lost. The original gives countries
  ## directors here.
  let (club, manager) = (game.clubs[team], game.managers[id])
  var words = if game.isNational(team) and not keepsDirectors:
    association & " have appointed $1 as the new $2 manager."
  else: "The $2 directors have appointed $1 as the new $3manager."
  if former.isSome: words.add " As a result, $4 now require a new manager."
  Message(team: team, title: manager.fullName & " Appointed",
          text: words % [manager.fullName, club.englishLongName,
                         (if manager.player.isSome: "player " else: ""),
                         (if former.isSome: game.clubs[former.get].englishLongName else: "")])

func offerJob*(game: Game; team: ClubId; id: ManagerId): Message =
  ## Ask a person whether they want to lead a team.
  let words = if game.isNational(team):
    association & " have offered the $1 manager job to $2. >Accept the job offer ?"
  else: "The $1 directors have offered the manager job to $2. >Accept the job offer ?"
  let manager = game.managers[id]
  Message(team: team, title: manager.secondName & " Offered Job", squad: some(team),
          text: words % [game.clubs[team].englishLongName, manager.fullName])

func tellRefusal*(game: Game; team: ClubId): Message =
  Message(team: team, title: "Offer Refused",
          text: "The $1 job offer has been refused." % game.clubs[team].englishLongName)

func tellApproach*(game: Game; team: ClubId; id: ManagerId; keepsSlips = false): Message =
  ## Another team wants one of the club's players as its player-manager. The original forgot a space
  ## and a full stop.
  let manager = game.managers[id]
  let player = game.players[manager.player.get]
  let clause = "He has a clause in his contract allowing him to take up any offer of a job in " &
    "management, so you cannot prevent him leaving"
  let rest = if player.isContractOver:
    " He is out of contract, so you cannot prevent him leaving."
  elif not player.canLeaveToManage: " >Refuse the approach ?"
  elif keepsSlips: clause
  else: " " & clause & "."
  Message(team: player.club.get, title: manager.secondName & " Offered Job",
          player: manager.player,
          text: "The $1 directors want to appoint $2 as their new player-manager." % [
            game.clubs[team].englishLongName, manager.fullName] & rest)

func tellRefusedApproach*(game: Game; team: ClubId; id: ManagerId): Message =
  let manager = game.managers[id]
  Message(team: game.players[manager.player.get].club.get, title: "Approach Refused",
          text: "$1's approach for $2 has been refused." % [
            game.clubs[team].englishLongName, manager.fullName])

func askToApply*(game: Game; team: ClubId; id: ManagerId): Message =
  Message(team: team, title: game.managers[id].fullName,
          text: "Put your name forward as a possible manager of $1 ?" %
            game.clubs[team].englishLongName)

func confirmApplication*(game: Game; team: ClubId; id: ManagerId): Message =
  Message(team: team, title: game.managers[id].fullName,
          text: "$1 acknowledge your interest." % game.clubs[team].englishLongName)
