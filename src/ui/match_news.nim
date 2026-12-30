## What the player is told about matches, before and after them.

import std/[options, sequtils, strutils]
import ../sim/games
import ../sim/clubs/neighbors
import ../sim/competitions/[competition_ranks, fixtures]
import ../sim/matches/[match_verdicts, matches]
import competition_news, display, languages, names, wording

# --- Match news ---
# What the player is told about matches when they are drawn, arranged, moved or called off.

type
  MatchNews* = object
    ## A message below the name of a competition.
    title*, text*: string
    canSeeDraw*: bool ## the message leads to all matches that were drawn
  DrawnTeams = array[MatchSide, array[2, Option[ClubId]]]
    ## Who was drawn. Where a replay is still to come it is one of two teams.

func tellOtherGround*(game: Game; ground, home: ClubId): string =
  ## Where a match is, such as ` at Wembley, London`, if it is not at home.
  if ground == home: return
  template owner: untyped = game.clubs[ground]
  let hasOwnName = owner.ground != owner.englishLongName
  if owner.town != "" and some(ground) != game.clubs[home].nation and owner.town notin owner.ground:
    if hasOwnName: " " & tr("at {ground}, {town}", ground = owner.ground, town = owner.town)
    else: "  " & tr("at  {town}", town = owner.town)
  elif hasOwnName: " " & tr("at {ground}", ground = owner.ground)
  else: ""

func letterOfGround*(game: Game; team, opponent, ground: ClubId): string =
  ## Whose ground it is for a team: `H` at home, `A` away and `N` on a neutral one.
  if game.isAtHome(team, ground): "H"
  elif game.isAtHome(opponent, ground): "A"
  else: "N"

func titleDraw(game: Game; id: CompetitionId; round: int; stage: string): MatchNews =
  ## A title for matches of a round. Only for some rounds are balls taken out of a hat.
  if stage == "": MatchNews(title: tr"Match Info")
  elif game.isFinal(id, round) or game.isPlayoff(id, round): MatchNews(title: stage)
  else: MatchNews(title: tr("{round} Draw", round = stage), canSeeDraw: true)

func longNames(game: Game; teams: array[MatchSide, ClubId]): array[MatchSide, string] =
  [homeSide: game.clubs[teams[homeSide]].englishLongName,
   awaySide: game.clubs[teams[awaySide]].englishLongName]

func tellAboutNew(game: Game; fixture: Fixture): Option[MatchNews] =
  ## What is said when a match is arranged for the first time. Those of leagues and groups, and
  ## second legs, are known already.
  let (id, number) = (fixture.competition, fixture.round)
  let round = game.round(id, number)
  if game.competitions[id].kind == league: return
  let names = game.longNames(fixture.teams)
  let (home, away) = (names[homeSide], names[awaySide])
  let day = fixture.date.describeMatchDay
  let ground = game.tellOtherGround(fixture.ground, fixture.teams[homeSide])
  var news: MatchNews
  case round.leg
  of singleMatch:
    if game.isInTable(id, number): return
    news = game.titleDraw(id, number, round.name(fullForm))
    news.text = tr("{home} will play {away} in the {round}. The match is scheduled for " &
                   "{day}{place}.", home = home, away = away,
                   round = game.nameRound(id, number, fullForm), day = day, place = ground)
  of replayedMatch:
    news.title = round.name(fullForm)
    news.text = tr("The {round} between {home} and {away} has been scheduled for {day}{place}.",
                   round = game.nameRound(id, number, fullForm), home = home, away = away,
                   day = day, place = ground)
  of firstLeg:
    news = game.titleDraw(id, number, round.name(fullStageForm))
    news.text = tr("{home} will play {away} in the {round}. The first leg ({club} at home) is " &
                   "scheduled for {day}.", home = home, away = away, day = day,
                   round = game.nameRound(id, number, fullStageForm),
                   club = game.clubs[fixture.teams[homeSide]].englishShortName)
  of secondLeg: return
  some(news)

func tellAboutMatch*(game: Game; fixture: Fixture; reason: string;
                     takesTitleForCup = false): Option[MatchNews] =
  ## What the player hears about a match that has got its day. A reason is only given for one that
  ## had another day before.
  if not fixture.teams.anyIt(game.concernsPlayers(it)) and
      not game.isGreatEvening(fixture.competition, fixture.round, takesTitleForCup): return
  if reason == "": return game.tellAboutNew(fixture)
  let names = game.longNames(fixture.teams)
  let news = tr("The {round} match between {home} and {away} has been re-scheduled for {day}.",
                round = game.nameRound(fixture.competition, fixture.round, fullForm),
                home = names[homeSide], away = names[awaySide],
                day = fixture.date.describeMatchDay)
  some(MatchNews(text: news & " " & reason,
                 title: tr("{home} v {away}",
                           home = game.clubs[fixture.teams[homeSide]].englishShortName,
                           away = game.clubs[fixture.teams[awaySide]].englishShortName)))

func explainClash*(game: Game; fixture: Fixture): string =
  ## Why another match cannot be on the day on which it was.
  tr("This is due to the clash with the {home} v {away} {round} match on the {day}.",
     home = game.clubs[fixture.teams[homeSide]].englishShortName,
     away = game.clubs[fixture.teams[awaySide]].englishShortName,
     round = game.nameRound(fixture.competition, fixture.round, fullForm),
     day = fixture.date.describeDay)

func tellAboutCancelled*(game: Game; fixture: Fixture; reason: string): Option[MatchNews] =
  ## What the player hears about a friendly match that will not be.
  if not fixture.teams.anyIt(game.concernsPlayers(it)): return
  let names = game.longNames(fixture.teams)
  let news = tr("The {round} match between {home} and {away} scheduled for {day} has been " &
                "cancelled.", round = game.nameRound(fixture.competition, fixture.round, fullForm),
                home = names[homeSide], away = names[awaySide],
                day = fixture.date.describeMatchDay)
  some(MatchNews(title: tr"Match Cancelled", text: news & " " & reason))

func tellAboutDraw*(game: Game; id: CompetitionId; teams: DrawnTeams): Option[MatchNews] =
  ## What the player hears when it is not known yet who will play each other in the current round.
  var candidates: seq[ClubId]
  for side in teams:
    for team in side:
      if team.isSome: candidates.add team.get
  if candidates.len <= teams.len or not candidates.anyIt(game.concernsPlayers(it)): return
  let number = game.competitions[id].currentRound
  let round = game.round(id, number)
  if game.competitions[id].kind == league or game.isInTable(id, number): return
  var names: array[MatchSide, string]
  for side, name in names.mpairs:
    for team in teams[side]:
      if team.isSome:
        let club = game.clubs[team.get].englishLongName
        name = if name == "": club else: tr("{team} or {other}", team = name, other = club)
  let form = if round.leg == firstLeg: fullStageForm else: fullForm
  var news = game.titleDraw(id, number, round.name(form))
  let roundName = game.nameRound(id, number, form)
  news.text = tr("{home} have been drawn to play {away} in the {round}.", home = names[homeSide],
                 away = names[awaySide], round = roundName)
  case round.leg
  of singleMatch: discard
  of firstLeg:
    news.text.add " " & tr("{home} will be at home in the first leg.", home = names[homeSide])
  of replayedMatch, secondLeg: return
  some(news)

func tellNextMatch*(game: Game; team: ClubId; fixture: Fixture): MatchNews =
  ## What a manager hears when the next match is not soon.
  MatchNews(title: tr"Next Fixture",
            text: tr("{team}'s next match is on the {day} against {opponent} ({round}).",
                     team = game.clubs[team].englishShortName, day = fixture.date.describeLongDay,
                     opponent = game.clubs[fixture.opponentOf(team)].englishLongName,
                     round = game.nameRound(fixture.competition, fixture.round, fullForm)))

# --- Friendly news ---
# What the player is told about the friendly matches of countries.

func tellAboutFriendlies*(game: Game; team: ClubId; opponents: seq[ClubId]): Message =
  ## Whom a country plays in a season.
  var list: seq[string]
  for opponent in opponents: list.add game.clubs[opponent].englishLongName
  let title = trCount(opponents.len, "{competition} Match", "{competition} Matches",
                      competition = game.competitions[game.famous[internationalFriendlies]].name)
  let text = trCount(opponents.len,
    "The Football Association has arranged for {team} to play a friendly match against " &
      "{opponents} during the coming season.",
    "The Football Association has arranged for {team} to play friendly matches against " &
      "{opponents} during the coming season.",
    team = game.clubs[team].englishLongName, opponents = list.joinNames)
  Message(team: team, title: title, text: text)

# --- Result news ---
# What is said after a match: about a trophy, a surprise, and to the manager.

func nameStage*(game: Game; match: Match): string =
  game.nameRound(match.competition.get, match.round, fullStageForm)

func score(match: Match; first, second: MatchSide): string =
  $match.teams[first].goals & "-" & $match.teams[second].goals

func tellTrophy*(game: Game; cup: CompetitionId; winner: ClubId): Message =
  ## To everybody.
  let text = tr("{team} win the {competition}", team = game.clubs[winner].englishLongName,
                competition = game.competitions[cup].name)
  Message(competition: some(cup), title: game.titleOfSeason, text: text, isLine: true)

func tellHost*(game: Game; cup: CompetitionId; year: int): Message =
  ## Where the tournament is held in that year.
  let host = game.clubs[game.competitions[cup].host.get].englishLongName
  Message(competition: some(cup), title: tr("{year} Host Nation", year = year),
          text: tr("{host} win the vote to host the {year} {competition} tournament.", host = host,
                   year = year, competition = game.competitions[cup].name))

func describeResult*(game: Game; match: Match; side: MatchSide): string =
  ## Such as `3-1 FA Challenge Cup Third Round win against Everton`, with the most goals first.
  let (goals, others) = (match.teams[side].goals, match.teams[side.other].goals)
  let first = if goals > others: side else: side.other
  let (score, round) = (match.score(first, first.other), game.nameStage(match))
  let opponent = game.clubs[match.teams[side.other].club.get].englishLongName
  if goals > others: tr("{score} {round} win against {opponent}", score = score, round = round,
                        opponent = opponent)
  elif goals == others: tr("{score} {round} draw against {opponent}", score = score, round = round,
                           opponent = opponent)
  else: tr("{score} {round} defeat against {opponent}", score = score, round = round,
           opponent = opponent)

func describeShock(game: Game; match: Match; side: MatchSide): string =
  let loser = game.clubs[match.teams[side].club.get].englishLongName
  let winner = game.clubs[match.teams[side.other].club.get].englishLongName
  let (round, score) = (game.nameStage(match), match.score(side.other, side))
  if match.teams[side].goals == match.teams[side.other].goals:
    tr("{loser} have suffered a shock penalty shootout defeat at the hands of {winner} in the " &
       "{round}.", loser = loser, winner = winner, round = round)
  elif game.isHomeDefeat(match, side):
    tr("{loser} have suffered a shock {score} home defeat at the hands of {winner} in the {round}.",
       loser = loser, score = score, winner = winner, round = round)
  else: tr("{loser} have suffered a shock {score} defeat at the hands of {winner} in the {round}.",
           loser = loser, score = score, winner = winner, round = round)

func tellShock*(game: Game; match: Match; side: MatchSide; shock: Shock): Message =
  ## A surprise that everybody hears of. It is the story of the winner if that is a small club.
  let (loser, winner) = (match.teams[side].club.get, match.teams[side.other].club.get)
  let text = game.describeShock(match, side)
  if shock == giantKilling: Message(team: winner, title: tr"Giant Killing Feat", text: text)
  else: Message(team: loser, title: tr"Shock Defeat", text: text)
