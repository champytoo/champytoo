## What boards of clubs and associations of countries say to and about managers.

import std/options
import ../sim/[games, teams]
import ../sim/managers/[boards, job_market]
import competition_news, display, languages, names, wording

# --- Board news ---
# What boards of clubs and associations of countries say about managers.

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

func tellOpinion*(game: Game; team: ClubId; finances: Finances; overflows = false): Message =
  ## What a board thinks of its manager, and of the money of the club.
  let security = game.security(team, overflows)
  result = Message(team: team, title: tr"Overall Performance",
                   text: security.describeMood(game.describeBoard(team)))
  if security <= worst: result.text.add " " & tr"Things must improve."
  elif security >= best: result.text.add " " & tr"Keep up the good work !"
  if not game.isNational(team): result.text.add " " & finances.describe

func tellParting*(game: Game; team: ClubId; hasResigned: bool): Message =
  ## A team parts with its manager.
  let club = game.clubs[team]
  let (name, manager) = (club.englishLongName, game.managers[club.manager.get].fullName)
  let news = if game.isLedByHuman(team):
    if game.isNational(team):
      tr("After a Football Association meeting, it has been decided to terminate your {team} " &
         "manager's contract with immediate effect.", team = name)
    else: tr("After an emergency board meeting, it has been decided to terminate your {team} " &
             "manager's contract with immediate effect.", team = name)
  elif hasResigned:
    tr("{manager} has resigned as manager of {team}.", manager = manager, team = name)
  else: tr("{manager} has been sacked as manager of {team}.", manager = manager, team = name)
  let title = if hasResigned: tr("{manager} Resigns", manager = manager)
              else: tr("{manager} Sacked", manager = manager)
  Message(team: team, title: title,
          text: news & " " & tr("{team} are now looking for a new manager.",
                                team = club.englishShortName))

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

# --- Board comments ---
# What a board tells its manager about results, and everybody about one who retires.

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

func tellRetirement*(game: Game; team: ClubId): Message =
  ## A manager stops for good.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  Message(team: team, title: tr("{manager} Retires", manager = manager.secondName),
          text: tr("{manager} has resigned from his job as {team} manager, and retired from " &
                   "football.", manager = manager.fullName, team = club.englishLongName) & " " &
                tr("{team} are now looking for a new manager.", team = club.englishShortName))
