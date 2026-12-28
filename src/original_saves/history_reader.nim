## The past of everybody and the reports of matches, all of them out of the original's files.

import std/[options, sequtils]
import ../io/[club_record_layouts, history_layouts, records]
import ../sim/[clubs, lists]
import ../sim/clubs/season_books
import ../sim/matches/matches
import ../sim/players/careers
import ../sim/teams/lineups
import fixture_reader, game_reader, match_reader, match_reports, original_memory, season_reader,
    stored_games

const careerSeasonSize = 24

func readCareers*(histories: Histories; players: int): seq[Career] =
  ## The career of each player. Behind its end all is 0, but a season can be without a year.
  result = @[]
  for player in 0 ..< players:
    let bytes = histories[playerHistories].item(playerHistories, player)
    var career: Career
    for number in 0 ..< mostSeasons:
      let season = bytes[number * careerSeasonSize ..< (number + 1) * careerSeasonSize]
      if season.allIt(it == '\0'): break
      career.add CareerSeason()
      season.readFields(career[^1])
    result.add career

func readPastSeasons*(histories: Histories; clubs, count: int): seq[seq[SeasonBook]] =
  ## The last seasons of each club before this one, the latest first.
  result = @[]
  for club in 0 ..< clubs:
    let bytes = histories[clubHistories].item(clubHistories, club)
    var books = newSeq[SeasonBook](min(count, pastSeasonCount))
    for number, book in books.mpairs:
      bytes[number * seasonBookSize ..< (number + 1) * seasonBookSize].readFields(book)
    result.add books

func withoutRest(report: MatchReport; lastShirt: int): MatchReport =
  ## The original's file does not have what is only of use during the match. Behind the last shirt
  ## it seems to say that the first of all players wore one.
  result = report
  for side, team in result.match.teams.mpairs:
    for shirt in lastShirt + 1 .. shirtCount:
      team.appearances[shirt].wearer = none(PlayerId)
      result.names[side][shirt] = ReportedName()
    for appearance in team.appearances.mitems: (appearance.ownLevel, appearance.level) = (0, 0)
  result.match.minute = 0
  result.match.period = firstHalf
  result.match.injuryTime = 0

proc readReports*(memory: OriginalMemory; histories: Histories): seq[MatchReport] =
  ## The reports of this season, of which the first has the number 1. To be read, each has to be in
  ## the place of the match that is played.
  let kept = memory.keepMatch
  result = @[]
  for number in 1 .. memory.countReports:
    memory.bringBack(KeptMatch(histories[matchFacts].item(matchFacts, number - 1)))
    let report = memory.readReport
    let lastShirt = lineupSize +
      memory.readCompetition(report.match.competition.get).substitutes
    result.add report.withoutRest(lastShirt)
  memory.bringBack(kept)
