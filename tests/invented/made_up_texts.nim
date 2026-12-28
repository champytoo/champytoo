## The files of the invented game that are no databases: more names, careers, comments and the
## best managers.

import std/[sequtils, strutils]
import io/[bytes, hall_of_fame_file, texts]
import sim/random
import sim/managers/manager_tables
import made_up_names, made_up_people, made_up_teams

const
  extraNames = 70
    ## Of each country. The original counts the comments among the names, and a list of names begins
    ## at a place by chance, up to 32767. With so many names that is the same person without them.
  careerOdds = 4 ## The past of one player in so many is known.
  lostYears = 10 ## In one career of so many the last year is missing.
  (noMore, noYear) = ('\xFF', '\0')
  commentNumbers = [
    0..5, 100..107, 200..207, 300..317, 400..424, 430..470, 500..505, 550..552, 600..607,
    650..651, 700..710, 800..805, 900..911, 1000..1005, 1100..1110, 1200..1206, 1300..1300,
    1400..1400, 1500..1500, 1600..1600, 1700..1700, 1800..1800, 1900..1900, 2000..2000]
    ## Of all that `src/ui/comments.nim` or whoever shows a match may look for.
  goals = 600 .. 607
  shortNews = ["The ball goes to <T>", "<T> is in the middle of it", "And now <T>"]

func makeExtraNames*(maker: var NameMaker; teams: TeamList): string =
  ## `EXNMES.TXT`: names for players who are made up later.
  result = ""
  for country in teams.countries:
    result.add country.name.toUpperAscii & "\r\n"
    for _ in 1 .. extraNames:
      let name = maker.makePerson
      result.add name.family & "," & name.first & "\r\n"

func sized(text: string): string = char(text.len) & text.encode

func toCareer(player: Person; random: var Random): string =
  ## The last five years, all at the same club.
  result = sized(player.family & "," & player.first) & player.country.sized &
    player.birthday.sized & char(player.caps) & char(player.goals)
  let lacksYear = random.isOneIn(lostYears)
  for year in 92 .. 96:
    result.add(if lacksYear and year == 96: noYear else: char(year))
    result.add player.club.sized & char(random.below(40)) & char(random.below(12))
  result.add noMore

func makeCareers*(players: seq[Person]; random: var Random): string =
  ## `PLHIST98.BIN`.
  var careers: seq[string]
  for player in players:
    if random.isOneIn(careerOdds): careers.add player.toCareer(random)
  result = '\0'.repeat(sizeof(int16))
  result.write 0, int16(careers.len)
  result.add careers.join

func makeComments*(): string =
  ## `ENG_MTCH.TXT`: two lines for each thing that can happen, one of them in two parts.
  var lines = @["Notes for writers, which are not shown"]
  for numbers in commentNumbers:
    for number in numbers:
      let text = if number in goals: "Goal for <T>" else: shortNews[number mod shortNews.len]
      for (pause, ending) in [('A', ""), ('B', "|what a day")]:
        lines.add '"' & ($number).align(4, '0') & pause & text & ending & '"'
  lines.join("\r\n")

func makeHall*(maker: var NameMaker; teams: TeamList): string =
  ## `HISCORES.BIN`.
  const (count, step) = (30, 100)
  let clubs = teams.clubs.filterIt(it.isInLeague)
  var best: seq[BestManager]
  for number in 0 ..< count:
    let name = maker.makePerson
    best.add BestManager(name: name.first & " " & name.family,
                         club: maker.random.pick(clubs).shortName, points: step * (count - number))
  best.toFile
