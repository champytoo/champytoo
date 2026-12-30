## What the boards of clubs and the associations of countries say to and about managers.

import std/options
import ../sim/[bugs, games, teams]
import ../sim/managers/[boards, job_market]
import display, languages, names, wording

# --- Opinions ---
# What a board thinks of its manager, and of the money of the club.

const (worst, best) = (3000, 7000) ## when a board says that things must improve, or gives praise

func describeBoard(game: Game; team: ClubId): string =
  if game.isNational(team): tr"The Football Association"
  else: tr("The {club} directors", club = game.clubs[team].englishLongName)

func describeMood(security: int; board: string): string =
  if security < 2500:
    tr("{board} are very disappointed with your overall performance as manager.", board = board)
  elif security < 3500:
    tr("{board} are disappointed with your overall performance as manager.", board = board)
  elif security < 5000:
    tr("{board} are less than satisfied with your overall performance as manager.", board = board)
  elif security < 6500:
    tr("{board} are satisfied with your overall performance as manager.", board = board)
  elif security < 7500:
    tr("{board} are pleased with your overall performance as manager.", board = board)
  elif security < 8500:
    tr("{board} are very pleased with your overall performance as manager.", board = board)
  else: tr("{board} are delighted with your overall performance as manager.", board = board)

func describeFunds(finances: Finances): tuple[words: string; isBad: bool] =
  let (funds, comfortable) = (finances.funds, finances.comfortable)
  if funds >= comfortable * 2: (tr"Our current financial position is excellent.", false)
  elif funds >= comfortable: (tr"Our current financial position is good.", false)
  elif funds >= comfortable * 0.5: (tr"Our current financial position is ok.", false)
  elif funds >= comfortable * 0.25: (tr"Our current financial position could be better.", true)
  elif funds >= finances.mostDebt: (tr"Our current financial position is precarious.", true)
  else: (tr("Our current financial position is poor. You are urged to sell players or cut the " &
            "wage bill."), true)

func describeProfit(profit: float; isBad: bool): string =
  ## What was earned in a month, which is a surprise if it does not go with the funds.
  let amount = describeMoney(abs(profit))
  if profit > 0:
    if isBad: tr("However in the last month we made a profit of {amount}.", amount = amount)
    else: tr("In the last month we made a profit of {amount}.", amount = amount)
  elif isBad: tr("In the last month we made a loss of {amount}.", amount = amount)
  else: tr("However in the last month we made a loss of {amount}.", amount = amount)

func describe(finances: Finances): string =
  let (words, isBad) = finances.describeFunds
  result = words
  if finances.lastProfit != 0: result.add " " & finances.lastProfit.describeProfit(isBad)

func tellOpinion*(game: Game; team: ClubId; finances: Finances;
                  kept: set[Bug] = {}): Message =
  ## The page with all of that.
  let security = game.security(team, kept)
  result = Message(team: team, title: tr"Overall Performance",
                   text: security.describeMood(game.describeBoard(team)))
  if security <= worst: result.text.add " " & tr"Things must improve."
  elif security >= best: result.text.add " " & tr"Keep up the good work !"
  if not game.isNational(team): result.text.add " " & finances.describe

# --- Jobs ---
# Who leaves a team, and who comes.

func describeVacancy(game: Game; team: ClubId): string =
  tr("{team} are now looking for a new manager.", team = game.clubs[team].englishShortName)

func describeDismissal*(game: Game; id: ClubId; manager: string): string =
  ## What is announced when a team has sacked its manager.
  let team = game.clubs[id].englishLongName
  let news = if not game.isLedByHuman(id):
    tr("{manager} has been sacked as manager of {team}.", manager = manager, team = team)
  elif game.isNational(id):
    tr("After a Football Association meeting, it has been decided to terminate your {team} " &
       "manager's contract with immediate effect.", team = team)
  else: tr("After an emergency board meeting, it has been decided to terminate your {team} " &
           "manager's contract with immediate effect.", team = team)
  news & " " & game.describeVacancy(id)

func tellParting*(game: Game; team: ClubId; hasResigned: bool): Message =
  ## A team parts with its manager. To a person it is always said that the team has decided so.
  let manager = game.managers[game.clubs[team].manager.get].fullName
  let text = if hasResigned and not game.isLedByHuman(team):
    tr("{manager} has resigned as manager of {team}.", manager = manager,
       team = game.clubs[team].englishLongName) & " " & game.describeVacancy(team)
  else: game.describeDismissal(team, manager)
  Message(team: team, text: text, title: if hasResigned: tr("{manager} Resigns", manager = manager)
                                         else: tr("{manager} Sacked", manager = manager))

func tellDoubts*(game: Game; team: ClubId): Message =
  ## A board thinks about parting with its manager.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get].fullName
  let board = game.describeBoard(team)
  let text = if not game.isNational(team):
    tr("{board} are considering your position as manager.", board = board)
  elif game.isLedByHuman(team):
    tr("{board} are considering your position as {team} manager.", board = board,
       team = club.englishLongName)
  else: tr("{board} are considering the position of {manager} as {team} manager.", board = board,
           manager = manager, team = club.englishLongName)
  Message(team: team, title: tr("{manager} To Go ?", manager = manager), text: text)

func tellAppointment*(game: Game; team: ClubId; id: ManagerId; former: Option[ClubId];
                      keepsDirectors = false): Message =
  ## A team has a new manager, whom another one may have lost. The original gives countries
  ## directors here.
  let (name, manager) = (game.clubs[team].englishLongName, game.managers[id].fullName)
  var text = if game.isNational(team) and not keepsDirectors:
    tr("The Football Association have appointed {manager} as the new {team} manager.",
       manager = manager, team = name)
  elif game.managers[id].player.isSome:
    tr("The {team} directors have appointed {manager} as the new player manager.", team = name,
       manager = manager)
  else: tr("The {team} directors have appointed {manager} as the new manager.", team = name,
           manager = manager)
  if former.isSome:
    text.add " " & tr("As a result, {team} now require a new manager.",
                      team = game.clubs[former.get].englishLongName)
  Message(team: team, title: tr("{manager} Appointed", manager = manager), text: text)

func offerJob*(game: Game; team: ClubId; id: ManagerId): Message =
  ## Ask a person whether they want to lead a team.
  let (name, manager) = (game.clubs[team].englishLongName, game.managers[id])
  let offer = if game.isNational(team):
    tr("The Football Association have offered the {team} manager job to {manager}.", team = name,
       manager = manager.fullName)
  else: tr("The {team} directors have offered the manager job to {manager}.", team = name,
           manager = manager.fullName)
  Message(team: team, title: tr("{manager} Offered Job", manager = manager.secondName),
          squad: some(team), text: offer & " " & tr">Accept the job offer ?")

func tellRefusal*(game: Game; team: ClubId): Message =
  Message(team: team, title: tr"Offer Refused",
          text: tr("The {team} job offer has been refused.",
                   team = game.clubs[team].englishLongName))

func tellApproach*(game: Game; team: ClubId; id: ManagerId; keepsSlips = false): Message =
  ## Another team wants one of the club's players as its player-manager. The original forgot a space
  ## and a full stop.
  let manager = game.managers[id]
  let player = game.players[manager.player.get]
  let clause = tr("He has a clause in his contract allowing him to take up any offer of a job in " &
                  "management, so you cannot prevent him leaving") # without its full stop
  let rest = if player.isContractOver:
    " " & tr"He is out of contract, so you cannot prevent him leaving."
  elif not player.canLeaveToManage: " " & tr">Refuse the approach ?"
  elif keepsSlips: clause
  else: " " & clause & "."
  Message(team: player.club.get, player: manager.player,
          title: tr("{manager} Offered Job", manager = manager.secondName),
          text: tr("The {team} directors want to appoint {manager} as their new player-manager.",
                   team = game.clubs[team].englishLongName, manager = manager.fullName) & rest)

func tellRefusedApproach*(game: Game; team: ClubId; id: ManagerId): Message =
  let manager = game.managers[id]
  Message(team: game.players[manager.player.get].club.get, title: tr"Approach Refused",
          text: tr("{team}'s approach for {manager} has been refused.",
                   team = game.clubs[team].englishLongName, manager = manager.fullName))

func askToApply*(game: Game; team: ClubId; id: ManagerId): Message =
  Message(team: team, title: game.managers[id].fullName,
          text: tr("Put your name forward as a possible manager of {team} ?",
                   team = game.clubs[team].englishLongName))

func confirmApplication*(game: Game; team: ClubId; id: ManagerId): Message =
  Message(team: team, title: game.managers[id].fullName,
          text: tr("{team} acknowledge your interest.",
                   team = game.clubs[team].englishLongName))

func tellRetirement*(game: Game; team: ClubId): Message =
  ## A manager stops for good.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  Message(team: team, title: tr("{manager} Retires", manager = manager.secondName),
          text: tr("{manager} has resigned from his job as {team} manager, and retired from " &
                   "football.", manager = manager.fullName, team = club.englishLongName) & " " &
                game.describeVacancy(team))

# --- Verdicts ---
# What a board tells its manager about results.

const
  boardMessage = english"Board Message"
  associationMessage = english"FA Message"
  smallestNews = 500 ## A board says nothing about smaller changes of its confidence.

func describeReaction(change: int; reason: string): string =
  ## How a board feels about something that changed its confidence so much.
  if change < -2500: tr("We are extremely disappointed at {reason}.", reason = reason)
  elif change < -1000: tr("We are very disappointed at {reason}.", reason = reason)
  elif change < -500: tr("We are disappointed at {reason}.", reason = reason)
  elif change < 1000: tr("We are pleased at {reason}.", reason = reason)
  elif change < 2500: tr("We are very pleased at {reason}.", reason = reason)
  else: tr("We are delighted at {reason}.", reason = reason)

func describeVerdict(change: int; reason: string): Option[string] =
  ## What a board says to its manager about something, if that is important enough.
  if change notin -smallestNews .. smallestNews - 1: some(change.describeReaction(reason))
  else: none(string)

func titleOfVerdict*(game: Game; id: ClubId): string =
  if game.isNational(id): associationMessage.tr else: boardMessage.tr

func describePosition*(verdict: int): Option[string] =
  ## What a board says about the place in the league, from how content it is with it; nothing if
  ## the place is as expected.
  if verdict in 4500 .. 5499: return
  some(if verdict < 2500: tr"We are very disappointed with the current league position."
       elif verdict < 3500: tr"We expect a much higher league position."
       elif verdict < 5000: tr"We expect a higher league position."
       elif verdict < 6500: tr"We are satisfied with the current league position."
       elif verdict < 7500: tr"We are pleased with the current league position."
       elif verdict < 8500: tr"We are very pleased with the current league position."
       else: tr"We are delighted with the current league position.")

func commentOnResult*(game: Game; team: ClubId; change: int; match: string): Option[Message] =
  ## A match that changed what the board thinks of its manager. Of small changes it says nothing.
  const smallest = 200
  if change in -smallest ..< smallest: return
  let text = if change < -600: tr("The {match} was an abysmal result.", match = match)
             elif change < -400: tr("The {match} was a very poor result.", match = match)
             elif change < -smallest: tr("The {match} was a poor result.", match = match)
             elif change < 400: tr("The {match} was a good result.", match = match)
             elif change < 600: tr("The {match} was a very good result.", match = match)
             else: tr("The {match} was a superb result.", match = match)
  some(Message(team: team, title: game.titleOfVerdict(team), text: text))

func commentOnEvent*(game: Game; team: ClubId; change: int; event: string): Option[Message] =
  ## The same about something that a team has reached or missed.
  let verdict = change.describeVerdict(event)
  if verdict.isNone: return
  some(Message(team: team, title: game.titleOfVerdict(team), text: verdict.get))
