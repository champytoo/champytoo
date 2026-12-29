## What the player is told about competitions: draws, tables, prizes, awards and deadlines.

import std/[options, sequtils]
import ../sim/[games, teams]
import ../sim/clubs/[club_years, finances]
import ../sim/competitions/[awards, outcomes]
import ../sim/transfers/transfer_windows
import display, languages, names, notices, wording

# --- Table news ---
# What is said about places in a table: to everybody when something is certain, and to a manager
# by the board.

type TableEvent* = enum
  ## What can become certain before the last match.
  titleWon, promotionWon, playoffPlaceWon, relegated, nextStageReached, nextStageMissed

const
  boardMessage = english"Board Message"
  associationMessage = english"FA Message"
  smallestNews = 500 ## A board says nothing about smaller changes of its confidence.

func concernsPlayers*(game: Game; id: ClubId): bool =
  ## Is it the team of a person, or of a country whose leagues are played?
  game.isLedByHuman(id) or game.isNational(id) and game.isPlayed(id)

func titleOfSeason*(game: Game): string =
  tr("Season {season}", season = describeSeason(game.season))

func describe*(game: Game; event: TableEvent; id: ClubId; competition: CompetitionId): string =
  let team = game.clubs[id].englishLongName
  case event
  of titleWon: tr("{team} win the {division} title", team = team,
                  division = game.competitions[competition].shortName)
  of promotionWon: tr("{team} win promotion", team = team)
  of playoffPlaceWon: tr("{team} secure a playoff place", team = team)
  of relegated: tr("{team} are relegated", team = team)
  of nextStageReached: tr("{team} qualify for the next stage", team = team)
  of nextStageMissed: tr("{team} fail to qualify for the next stage", team = team)

func describeMood(change: int; reason: string): string =
  ## How a board feels about something that changed its confidence so much.
  if change < -2500: tr("We are extremely disappointed at {reason}.", reason = reason)
  elif change < -1000: tr("We are very disappointed at {reason}.", reason = reason)
  elif change < -500: tr("We are disappointed at {reason}.", reason = reason)
  elif change < 1000: tr("We are pleased at {reason}.", reason = reason)
  elif change < 2500: tr("We are very pleased at {reason}.", reason = reason)
  else: tr("We are delighted at {reason}.", reason = reason)

func describeVerdict*(change: int; reason: string): Option[string] =
  ## What a board says to its manager about something, if that is important enough.
  if change notin -smallestNews .. smallestNews - 1: some(change.describeMood(reason))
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
  news & " " & tr("{team} are now looking for a new manager.",
                  team = game.clubs[id].englishShortName)

# --- Draw news ---
# What the player is told about draws besides the ties: who is seeded, who is in which group, and
# who may not take part.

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

# --- Prize news ---
# Telling a team about money that it has won.

func tellPrize*(game: Game; team: ClubId; prize: Prize): Message =
  ## What was won, and with what.
  let id = prize.competition
  let (name, competition) = (game.clubs[team].englishLongName, game.competitions[id].name)
  let amount = describeMoney(prize.amount)
  let text = case prize.reason
    of reachedRound:
      tr("{team} have been awarded {amount} for reaching the {round}.", team = name,
         amount = amount, round = game.nameRound(id, prize.round, fullStageForm))
    of wonPoints:
      trCount(prize.points,
        "{team} have been awarded {amount} for the point gained in today's {round} match.",
        "{team} have been awarded {amount} for the {points} points gained in today's {round} " &
          "match.", team = name, amount = amount, points = spell(prize.points),
        round = game.nameRound(id, prize.matchRound, fullForm))
    of finishedAt:
      tr("{team} have been awarded {amount} for finishing {place} in the {competition}.",
         team = name, amount = amount, place = ordinal(prize.place), competition = competition)
    of sharedTitle: tr("{team} have been awarded {amount} for sharing the {competition}.",
                       team = name, amount = amount, competition = competition)
    of wonTitle: tr("{team} have been awarded {amount} for winning the {competition}.",
                    team = name, amount = amount, competition = competition)
  Message(team: team, title: tr"Prize Money", text: text)

# --- Award news ---
# What a person is told when somebody of their club wins an award.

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

# --- Season news ---
# What people are told at the end of a season, and what they see while they wait for the next one.

func describeRetirement*(player: Player; team: ClubId; today: Date): Message =
  ## The page about a player who stops playing.
  let (name, age) = (player.fullName, player.age(today))
  let text = if player.endsCareer:
    tr("{player} has retired from professional football at the age of {age} following a long " &
       "term injury.", player = name, age = age)
  else: tr("{player} has retired from professional football at the age of {age}.", player = name,
           age = age)
  Message(team: team, title: tr"Squad News", text: text)

func describeGift*(club: Club; id: ClubId; gift: float): Message =
  ## The page about money that a club got from its owners.
  let funds = club.countFunds
  let rest =
    if funds > 0: tr("There is now {funds} available to buy new players.",
                     funds = describePrice(funds))
    else: tr"However, there is still no money available for buying new players."
  Message(team: id, title: tr"Board Message",
          text: tr("{amount} cash has been injected into the club.",
                   amount = describeMoney(gift)) & " " & rest)

func describeGrowth*(club: Club; id: ClubId; growth: Growth): Message =
  ## The page about new seats.
  Message(team: id, title: tr"Increase in Ground Capacity",
          text: tr("Due to an expected increase in our attendances, the board has decided to " &
                   "build {seats} new seats, at a cost of {cost}. This will result in a new " &
                   "ground capacity of {capacity} for the start of the new season.",
                   seats = growth.seats, cost = describeMoney(roundDown(growth.cost)),
                   capacity = club.capacity))

func describeSeasonEnd*(season: int; work: string): Message =
  ## The page for the time that a part of the work takes.
  Message(heading: gameName, text: work, isLine: true,
          title: tr("End of season {season}", season = describeSeason(season)))

# --- Deadline news ---
# The news of when clubs may change players.

func tellDeadline*(game: Game; country: ClubId; news: DeadlineNews): Message =
  let name = game.clubs[country].englishLongName
  let text = case news
    of reopened:
      tr("Transfers involving clubs in {country} are now permitted again.", country = name)
    of twoWeeksLeft:
      tr("The deadline for transfers involving clubs in {country} passes in two weeks.",
         country = name)
    of lastDay:
      tr("The deadline for transfers involving clubs in {country} passes at the end of today.",
         country = name)
    of passed: tr("The deadline for transfers involving clubs in {country} has now passed.",
                  country = name)
  Message(team: country, title: tr"Transfer Deadline", text: text)
