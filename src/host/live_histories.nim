## The past of everybody and the reports of matches, all of them out of the original's files.

import std/sequtils
import ../io/[club_record_layouts, history_layouts, records]
import ../sim/[careers, matches, season_books]
import computer, disk, history_files, live_fixtures, live_game, live_match,
    live_records, match_reports

const careerSeasonSize = 24

func item(contents: string; file: HistoryFile; number: int): string =
  ## What the file has about one player, club or match.
  let size = file.itemSize
  contents[number * size ..< (number + 1) * size]

proc readHistory(computer: Computer; file: HistoryFile): string =
  computer.disk.readWritten(file.nameIn(computer.memory.readSlot))

proc readCareers*(computer: Computer): seq[Career] =
  ## The career of each player. Behind its end all is 0, but a season can be without a year.
  let contents = computer.readHistory(playerHistories)
  for player in 0 ..< computer.memory.countPlayers:
    let bytes = contents.item(playerHistories, player)
    var career: Career
    for number in 0 ..< mostSeasons:
      let season = bytes[number * careerSeasonSize ..< (number + 1) * careerSeasonSize]
      if season.allIt(it == '\0'): break
      career.add CareerSeason()
      season.readFields(career[^1])
    result.add career

proc readPastSeasons*(computer: Computer; count: int): seq[seq[SeasonBook]] =
  ## The last seasons of each club before this one, the latest first.
  let contents = computer.readHistory(clubHistories)
  for club in 0 ..< computer.memory.countClubs:
    let bytes = contents.item(clubHistories, club)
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

proc readReports*(computer: Computer): seq[MatchReport] =
  ## The reports of this season, of which the first has the number 1. To be read, each has to be in
  ## the place of the match that is played.
  let count = computer.memory.countReports
  if count == 0: return
  let contents = computer.readHistory(matchFacts)
  let kept = computer.memory.keepMatch
  for number in 1 .. count:
    computer.memory.bringBack(KeptMatch(contents.item(matchFacts, number)))
    result.add computer.readReport.withoutRest
  computer.memory.bringBack(kept)
