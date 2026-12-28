## The parts of a player's page about his health and bans, his contract, and his future.

import std/[options, strutils]
import ../sim/games
import ../sim/players/[bans, injuries]
import ../sim/teams/[availability, squads]
import money, page, wording

type Fact* = tuple[name, text: string]
  ## A line of such a part. Without a name it goes on with what is above it.

const
  factsArea = area(20, 170, 601, 186)
  rows = 11
  columnWeights = [3, 5]
  clausesRow = 3 ## at the earliest
  nothing = "-"
  banNames: array[BanKind, string] = ["Domestic bans", "European bans", "International bans"]
  bonusTexts*: array[Bonus, string] = ["a win bonus", "a goal bonus", "a promotion bonus",
    "a domestic trophy bonus", "a European trophy bonus"]
  clauseTexts: array[ReleaseClause, string] = ["a big-club release clause",
    "a relegation release clause", "a non-promotion release clause",
    "a free transfer on expiry", "a management job offer release clause"]
  statusTexts: array[TransferStatus, string] = ["Unknown", "Transfer listed by club",
    "Transfer listed by request", "Listed for loan", "On a free transfer", "Unavailable"]

func describeInjury(player: Player): string =
  if player.daysInjured == 0: "None"
  elif player.isInjuryKnown: "Suffering from " & $player.injury
  else: "Suffering from " & $player.injury.bodyPart

func describeBan(ban: Ban; today: Date): string =
  let matches = "Suspended for " & ban.matches.spell &
    (if ban.matches > 1: " matches" else: " match")
  case ban.state(today)
  of notBanned: nothing
  of bannedNow: matches
  of bannedLater: matches & " starting " & ban.start.get.describeDay

func listHealth*(player: Player; today: Date): seq[Fact] =
  ## What keeps him from playing.
  let isInjured = player.daysInjured != 0
  result.add ("Injuries", player.describeInjury)
  result.add ("Period out",
              if not isInjured: nothing
              elif not player.isInjuryKnown: "Not yet known"
              else: player.daysInjured.describeAbsence.capitalizeAscii)
  result.add ("Physical condition",
              if isInjured: nothing else: $player.physicalCondition & "%")
  for kind, ban in player.bans: result.add (banNames[kind], ban.describeBan(today))

func describeContractEnd(player: Player): string =
  if not player.isContractOver and player.contractEnds.isSome:
    player.contractEnds.get.shortDate & (if player.hasWorkPermit: "" else: " No Work Permit")
  elif player.transferStatus == released: nothing
  else: "Out of contract"

func addTerms(facts: var seq[Fact]; name: string; terms: seq[string]) =
  ## Some of what a contract says, a line for each.
  for i, term in terms:
    facts.add (if i == 0: (name, term.capitalizeAscii) else: ("", "+ " & term))
  if terms.len == 0: facts.add (name, nothing)

func listContract*(player: Player): seq[Fact] =
  ## What binds him to his club.
  var bonuses, clauses: seq[string]
  if not player.isContractOver:
    for bonus in player.bonuses: bonuses.add bonusTexts[bonus]
    for clause in player.clauses: clauses.add clauseTexts[clause]
  result.add ("Contract expires", player.describeContractEnd)
  result.add ("Basic wage", if player.isContractOver: nothing
                            elif player.wage == 0: ""
                            else: player.wage.describeMoney)
  result.addTerms("Bonuses", bonuses)
  while result.len < clausesRow: result.add ("", "")
  result.addTerms("Clauses", clauses)

func listFuture*(player: Player; news: TransferNews): seq[Fact] =
  ## Whether he may leave, and what for.
  func orNothing(text: string): string = (if text == "": nothing else: text)
  @[("Availability", statusTexts[player.transferStatus]),
    ("Value", news.value.describePrice),
    ("Firm offers", news.bidders.orNothing),
    ("Interested", news.suitors.orNothing),
    ("Future", if news.complaint != "": news.complaint
               elif player.transferStatus == released: nothing
               else: "Happy to stay at the club")]

func addFacts*(page: var Page; facts: seq[Fact]) =
  ## The lines, in rows of their own that are all there. More than fit are left out.
  for row, line in factsArea.rows(rows):
    let columns = line.columns(columnWeights)
    for column in columns: page.addPanel(column)
    if row < facts.len:
      page.writeLeft(columns[0], "  " & facts[row].name, style(small, silver).onShade)
      page.writeLeft(columns[1], "  " & facts[row].text, style(small, gold).onShade)
