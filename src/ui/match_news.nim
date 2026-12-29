## What the player is told about matches when they are drawn, arranged, moved or called off.

import std/[options, strutils]
import ../sim/[games, teams]
import ../sim/competitions/[competition_ranks, fixtures]
import ../sim/matches/matches
import dates, languages, round_names, wording

type
  MatchNews* = object
    ## A message below the name of a competition.
    title*, text*: string
    canSeeDraw*: bool ## the message leads to all matches that were drawn
  DrawnTeams* = array[MatchSide, array[2, Option[ClubId]]]
    ## Who was drawn. Where a replay is still to come it is one of two teams.

func describeGround*(game: Game; ground, home: ClubId): string =
  ## Where a match is, such as ` at Wembley, London`, if it is not at home.
  if ground == home: return
  template owner: untyped = game.clubs[ground]
  let hasOwnName = owner.ground != owner.englishLongName
  if owner.town != "" and some(ground) != game.clubs[home].nation and owner.town notin owner.ground:
    if hasOwnName: " " & tr("at {ground}, {town}", ground = owner.ground, town = owner.town)
    else: "  " & tr("at  {town}", town = owner.town)
  elif hasOwnName: " " & tr("at {ground}", ground = owner.ground)
  else: ""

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
  let ground = game.describeGround(fixture.ground, fixture.teams[homeSide])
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
  if not game.concernsPlayer(fixture.teams): return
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
  if candidates.len <= teams.len or not game.concernsPlayer(candidates): return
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
  let opponent = fixture.teams[if fixture.teams[homeSide] == team: awaySide else: homeSide]
  MatchNews(title: tr"Next Fixture",
            text: tr("{team}'s next match is on the {day} against {opponent} ({round}).",
                     team = game.clubs[team].englishShortName, day = fixture.date.describeLongDay,
                     opponent = game.clubs[opponent].englishLongName,
                     round = game.nameRound(fixture.competition, fixture.round, fullForm)))
