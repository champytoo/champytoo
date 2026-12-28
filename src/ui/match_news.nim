## What the player is told about matches when they are drawn, arranged, moved or called off.

import std/[options, strutils]
import ../sim/[games, teams]
import ../sim/competitions/[competition_ranks, fixtures]
import ../sim/matches/matches
import dates, months, round_names, wording

type
  MatchNews* = object
    ## A message below the name of a competition.
    title*, text*: string
    canSeeDraw*: bool ## the message leads to all matches that were drawn
  DrawnTeams* = array[MatchSide, array[2, Option[ClubId]]]
    ## Who was drawn. Where a replay is still to come it is one of two teams.

const
  matchNews = "Match Info"
  versus = "v"
  scheduled = "$# will play $# in the $#. The match is scheduled for $#$#."
  scheduledLegs = "$# will play $# in the $#. The first leg ($# at home) is scheduled for $#."
  scheduledReplay = "The $# between $# and $# has been scheduled for $#$#."
  rescheduled = "The $# match between $# and $# has been re-scheduled for $#. $#"
  cancelled = "The $# match between $# and $# scheduled for $# has been cancelled. $#"
  clashed = "This is due to the clash with the $# v $# $# match on the $# $#."
  drawn = "$# have been drawn to play $# in the $#."
  nextMatch = "$#'s next match is on the $# of $# against $# ($#)."
  drawnLegs = drawn & " $# will be at home in the first leg."

func describeGround*(game: Game; ground, home: ClubId): string =
  ## Where a match is, such as ` at Wembley, London`, if it is not at home.
  if ground == home: return
  template owner: untyped = game.clubs[ground]
  result = ""
  if owner.ground != owner.englishLongName: result = " at " & owner.ground
  if owner.town != "" and some(ground) != game.clubs[home].nation and owner.town notin owner.ground:
    result = if result == "": "  at  " & owner.town else: result & ", " & owner.town

func titleDraw(game: Game; id: CompetitionId; round: int; stage: string): MatchNews =
  ## A title for matches of a round. Only for some rounds are balls taken out of a hat.
  if stage == "": MatchNews(title: matchNews)
  elif game.isFinal(id, round) or game.isPlayoff(id, round): MatchNews(title: stage)
  else: MatchNews(title: stage & " Draw", canSeeDraw: true)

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
  let ground = game.describeGround(fixture.ground, fixture.teams[homeSide])
  var news: MatchNews
  case round.leg
  of singleMatch:
    if game.isInTable(id, number): return
    news = game.titleDraw(id, number, round.name(fullForm))
    news.text = scheduled % [home, away, game.nameRound(id, number, fullForm), day, ground]
  of replayedMatch:
    news.title = round.name(fullForm)
    news.text = scheduledReplay % [game.nameRound(id, number, fullForm), home, away, day, ground]
  of firstLeg:
    news = game.titleDraw(id, number, round.name(fullStageForm))
    news.text = scheduledLegs % [home, away, game.nameRound(id, number, fullStageForm),
                                 game.clubs[fixture.teams[homeSide]].englishShortName, day]
  of secondLeg: return
  some(news)

func concernsPlayer(game: Game; teams: openArray[ClubId]): bool =
  ## Is it about a team of somebody who plays, or about a country whose leagues are played?
  for team in teams:
    if game.isLedByHuman(team) or game.isNational(team) and game.isPlayed(team): return true
  false

func tellAboutMatch*(game: Game; fixture: Fixture; reason: string): Option[MatchNews] =
  ## What the player hears about a match that has got its day. A reason is only given for one that
  ## had another day before.
  if not game.concernsPlayer(fixture.teams) and
      not game.isGreatEvening(fixture.competition, fixture.round): return
  if reason == "": return game.tellAboutNew(fixture)
  let names = game.longNames(fixture.teams)
  some(MatchNews(
    title: [game.clubs[fixture.teams[homeSide]].englishShortName, versus,
            game.clubs[fixture.teams[awaySide]].englishShortName].join(" "),
    text: rescheduled % [game.nameRound(fixture.competition, fixture.round, fullForm),
                         names[homeSide], names[awaySide], fixture.date.describeMatchDay, reason]))

func explainClash*(game: Game; fixture: Fixture): string =
  ## Why another match cannot be on the day on which it was.
  clashed % [game.clubs[fixture.teams[homeSide]].englishShortName,
             game.clubs[fixture.teams[awaySide]].englishShortName,
             game.nameRound(fixture.competition, fixture.round, fullForm),
             ordinal(fixture.date.day), shortMonthName(fixture.date.month)]

func tellAboutCancelled*(game: Game; fixture: Fixture; reason: string): Option[MatchNews] =
  ## What the player hears about a friendly match that will not be.
  if not game.concernsPlayer(fixture.teams): return
  let names = game.longNames(fixture.teams)
  some(MatchNews(title: "Match Cancelled", text: cancelled % [
    game.nameRound(fixture.competition, fixture.round, fullForm), names[homeSide], names[awaySide],
    fixture.date.describeMatchDay, reason]))

func tellAboutDraw*(game: Game; id: CompetitionId; teams: DrawnTeams): Option[MatchNews] =
  ## What the player hears when it is not known yet who will play each other in the current round.
  var candidates: seq[ClubId]
  for side in teams:
    for team in side:
      if team.isSome: candidates.add team.get
  if candidates.len <= teams.len or not game.concernsPlayer(candidates): return
  let number = game.competitions[id].currentRound
  let round = game.round(id, number)
  if game.competitions[id].kind == league or game.isInTable(id, number): return
  var names: array[MatchSide, string]
  for side, name in names.mpairs:
    for team in teams[side]:
      if team.isSome:
        if name != "": name.add " or "
        name.add game.clubs[team.get].englishLongName
  let form = if round.leg == firstLeg: fullStageForm else: fullForm
  var news = game.titleDraw(id, number, round.name(form))
  let roundName = game.nameRound(id, number, form)
  case round.leg
  of singleMatch: news.text = drawn % [names[homeSide], names[awaySide], roundName]
  of firstLeg:
    news.text = drawnLegs % [names[homeSide], names[awaySide], roundName, names[homeSide]]
  of replayedMatch, secondLeg: return
  some(news)

func tellNextMatch*(game: Game; team: ClubId; fixture: Fixture): MatchNews =
  ## What a manager hears when the next match is not soon.
  let opponent = fixture.teams[if fixture.teams[homeSide] == team: awaySide else: homeSide]
  MatchNews(title: "Next Fixture", text: nextMatch % [
    game.clubs[team].englishShortName, ordinal(fixture.date.day),
    monthNames[fixture.date.month - 1], game.clubs[opponent].englishLongName,
    game.nameRound(fixture.competition, fixture.round, fullForm)])
