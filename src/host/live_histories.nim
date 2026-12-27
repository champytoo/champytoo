## The past of everybody and the reports of matches, all of them out of the original's files.

import std/sequtils
import ../io/[club_record_layouts, history_layouts, records]
import ../sim/[careers, matches, season_books]
import guest_memory, live_fixtures, live_match, live_records, match_reports, stored_games

const careerSeasonSize = 24

func readCareers*(histories: Histories; players: int): seq[Career] =
  ## The career of each player. Behind its end all is 0, but a season can be without a year.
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
  for club in 0 ..< clubs:
    let bytes = histories[clubHistories].item(clubHistories, club)
    var books = newSeq[SeasonBook](min(count, pastSeasonCount))
    for number, book in books.mpairs:
      bytes[number * seasonBookSize ..< (number + 1) * seasonBookSize].readFields(book)
    result.add books

func withoutRest(report: MatchReport): MatchReport =
  ## The original's file does not have what is only of use during the match.
  result = report
  for team in result.match.teams.mitems:
    for appearance in team.appearances.mitems: (appearance.ownLevel, appearance.level) = (0, 0)
  result.match.minute = 0
  result.match.period = firstHalf
  result.match.injuryTime = 0

proc readReports*(memory: GuestMemory; histories: Histories): seq[MatchReport] =
  ## The reports of this season, of which the first has the number 1. To be read, each has to be in
  ## the place of the match that is played.
  let kept = memory.keepMatch
  for number in 1 .. memory.countReports:
    memory.bringBack(KeptMatch(histories[matchFacts].item(matchFacts, number)))
    result.add memory.readReport.withoutRest
  memory.bringBack(kept)
