## The parts of a player's page about his health and bans, his contract, and his future.

import std/[options, unicode]
import ../sim/games
import ../sim/players/[bans, injuries]
import ../sim/teams/[availability, squads]
import languages, money, page, wording

type Fact* = tuple[name, text: string]
  ## A line of such a part. Without a name it goes on with what is above it.

const
  factsArea = area(20, 170, 601, 186)
  rows = 11
  columnWeights = [3, 5]
  clausesRow = 3 ## at the earliest
  nothing = "-"
  banNames: array[BanKind, Text] = [
    english"Domestic bans", english"European bans", english"International bans"]
  bonusTexts*: array[Bonus, Text] = [
    english"a win bonus", english"a goal bonus", english"a promotion bonus",
    english"a domestic trophy bonus", english"a European trophy bonus"]
  clauseTexts: array[ReleaseClause, Text] = [
    english"a big-club release clause", english"a relegation release clause",
    english"a non-promotion release clause", english"a free transfer on expiry",
    english"a management job offer release clause"]
  statusTexts: array[TransferStatus, Text] = [
    english"Unknown", english"Transfer listed by club", english"Transfer listed by request",
    english"Listed for loan", english"On a free transfer", english"Unavailable"]

func describeInjury(player: Player): string =
  if player.daysInjured == 0: tr("None", context = "no injuries")
  elif player.isInjuryKnown: tr("Suffering from {injury}", injury = player.injury.trName)
  else: tr("Suffering from {injury}", injury = player.injury.bodyPart.trName)

func describeBan(ban: Ban; today: Date): string =
  let matches = trCount(ban.matches, "{number} match", "{number} matches",
                        number = ban.matches.spell)
  case ban.state(today)
  of notBanned: nothing
  of bannedNow: tr("Suspended for {matches}", matches = matches)
  of bannedLater: tr("Suspended for {matches} starting {day}", matches = matches,
                     day = ban.start.get.describeDay)

func listHealth*(player: Player; today: Date): seq[Fact] =
  ## What keeps him from playing.
  let isInjured = player.daysInjured != 0
  result.add (tr"Injuries", player.describeInjury)
  result.add (tr"Period out",
              if not isInjured: nothing
              elif not player.isInjuryKnown: tr"Not yet known"
              else: player.daysInjured.describeAbsence.capitalize)
  result.add (tr"Physical condition",
              if isInjured: nothing else: $player.physicalCondition & "%")
  for kind, ban in player.bans: result.add (banNames[kind].tr, ban.describeBan(today))

func describeContractEnd(player: Player): string =
  if not player.isContractOver and player.contractEnds.isSome:
    let day = player.contractEnds.get.shortDate
    if player.hasWorkPermit: day else: tr("{day} No Work Permit", day = day)
  elif player.transferStatus == released: nothing
  else: tr"Out of contract"

func addTerms(facts: var seq[Fact]; name: string; terms: seq[string]) =
  ## Some of what a contract says, a line for each.
  for i, term in terms:
    facts.add (if i == 0: (name, term.capitalize) else: ("", "+ " & term))
  if terms.len == 0: facts.add (name, nothing)

func listContract*(player: Player): seq[Fact] =
  ## What binds him to his club.
  var bonuses, clauses: seq[string]
  if not player.isContractOver:
    for bonus in player.bonuses: bonuses.add bonusTexts[bonus].tr
    for clause in player.clauses: clauses.add clauseTexts[clause].tr
  result.add (tr"Contract expires", player.describeContractEnd)
  result.add (tr"Basic wage", if player.isContractOver: nothing
                              elif player.wage == 0: ""
                              else: player.wage.describeMoney)
  result.addTerms(tr"Bonuses", bonuses)
  while result.len < clausesRow: result.add ("", "")
  result.addTerms(tr"Clauses", clauses)

func listFuture*(player: Player; news: TransferNews): seq[Fact] =
  ## Whether he may leave, and what for.
  func orNothing(text: string): string = (if text == "": nothing else: text)
  @[(tr"Availability", statusTexts[player.transferStatus].tr),
    (tr"Value", news.value.describePrice),
    (tr"Firm offers", news.bidders.orNothing),
    (tr("Interested", context = "the clubs that think of buying a player"),
     news.suitors.orNothing),
    (tr"Future", if news.complaint != "": news.complaint
                 elif player.transferStatus == released: nothing
                 else: tr"Happy to stay at the club")]

func addFacts*(page: var Page; facts: seq[Fact]) =
  ## The lines, in rows of their own that are all there. More than fit are left out.
  for row, line in factsArea.rows(rows):
    let columns = line.columns(columnWeights)
    for column in columns: page.addPanel(column)
    if row < facts.len:
      page.writeLeft(columns[0], "  " & facts[row].name, style(small, silver).onShade)
      page.writeLeft(columns[1], "  " & facts[row].text, style(small, gold).onShade)
