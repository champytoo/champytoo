## The numbers about what a player did in a match, and what they mean.

import ../sim/matches/matches
import languages

type
  Count* = enum
    ## What the page of one team tells of each player. The first ones are deeds.
    passesMade, passesCompleted, passesToChance, tacklesTried, tacklesWon, tacklesAgainstChance,
    headersTried, headersWon, headersForChance, opponentsPassed, assistsGiven, shotsTried,
    shotsOnTarget, goalsScored, conditionNow, overallRating

const
  explanations: array[Count, tuple[title, text: Text]] = [
    passesMade: (english"Passes",
      english"The total number of passes made by the player during the match."),
    passesCompleted: (english"Passes Complete",
      english("The number of passes made by the player which reached the player they were " &
              "intended for.")),
    passesToChance: (english"Key Passes",
      english("The number of passes made by the player which created a goalscoring opportunity " &
              "for a team mate.")),
    tacklesTried: (english"Tackles",
      english("The total number of tackles made by the player during the match. For " &
              "goalkeepers, this is the number of interceptions.")),
    tacklesWon: (english"Tackles Won",
      english("The number of tackles made by the player which were successful. For goalkeepers, " &
              "this is the number of interceptions.")),
    tacklesAgainstChance: (english"Key Tackles",
      english("The number of tackles made by the player which prevented a goalscoring " &
              "opportunity for the opposition. For goalkeepers, this is the number of " &
              "interceptions.")),
    headersTried: (english"Headers",
      english("The total number of headers made by the player during the match. For " &
              "goalkeepers, this is his handling of high balls.")),
    headersWon: (english"Headers Won",
      english("The number of headers made by the player which were won. For goalkeepers, this " &
              "is his handling of high balls.")),
    headersForChance: (english"Key Headers",
      english("The number of key headers made by the player. These can be defensive or " &
              "attacking headers. For goalkeepers, this is his handling of high balls.")),
    opponentsPassed: (english"Runs Past Opponents",
      english"The number of times a player in possesion took on and beat an opponent."),
    assistsGiven: (english"Assists",
      english"The number goals created by the player from open play."),
    shotsTried: (english"Shots",
      english"The number of shots on goal attempted by the player."),
    shotsOnTarget: (english"Shots On Target",
      english"The number of shots attempted by the player which were on target."),
    goalsScored: (english"Goals",
      english"The number of goals scored by the player."),
    conditionNow: (english"Condition",
      english("The player's physical condition. The lower the number, the more tired/unfit the " &
              "player.")),
    overallRating: (english"Overall Rating",
      english("A rating from 1-10 indicating how well the player performed overall. The higher " &
              "the number, the better he performed."))]
  wholeCondition = 10000

func heading*(count: Count): string =
  ## What stands above the numbers.
  case count
  of passesMade: tr("Pas", context = "passes")
  of passesCompleted: tr("Cmp", context = "passes completed")
  of passesToChance: tr("Key", context = "key passes")
  of tacklesTried: tr("Tck", context = "tackles")
  of tacklesWon: tr("Won", context = "tackles won")
  of tacklesAgainstChance: tr("Key", context = "key tackles")
  of headersTried: tr("Hea", context = "headers")
  of headersWon: tr("Won", context = "headers won")
  of headersForChance: tr("Key", context = "key headers")
  of opponentsPassed: tr("Rpo", context = "runs past opponents")
  of assistsGiven: tr("Ass", context = "assists")
  of shotsTried: tr("Sh", context = "shots")
  of shotsOnTarget: tr("On", context = "shots on target")
  of goalsScored: tr("Gls", context = "goals")
  of conditionNow: tr("Con", context = "physical condition")
  of overallRating: tr("Ovr", context = "overall rating")

func explain*(count: Count): tuple[title, text: string] =
  ## What a heading stands for.
  (explanations[count].title.tr, explanations[count].text.tr)

func count*(appearance: Appearance; count: Count): int =
  ## A number about a player.
  template tallies: untyped = appearance.tallies
  func sumTried(deeds: set[Deed]): int =
    result = 0
    for deed in deeds: result += tallies[deed].tried
  func sumDone(deeds: set[Deed]): int =
    result = 0
    for deed in deeds: result += tallies[deed].done
  const headed = {headers, keyHeaders, clearances, keyClearances}
  case count
  of passesMade: {passes, keyPasses}.sumTried
  of passesCompleted: {passes, keyPasses}.sumDone
  of passesToChance: tallies[keyPasses].done
  of tacklesTried: {tackles, keyTackles}.sumTried
  of tacklesWon: tallies[tackles].done + max(0, tallies[keyTackles].done)
  of tacklesAgainstChance: max(0, tallies[keyTackles].done)
  of headersTried: headed.sumTried
  of headersWon: headed.sumDone
  of headersForChance: {keyHeaders, keyClearances}.sumDone
  of opponentsPassed: appearance.dribbles
  of assistsGiven: appearance.assists
  of shotsTried: tallies[shots].tried
  of shotsOnTarget: tallies[shots].done
  of goalsScored: appearance.goals
  of conditionNow: appearance.fitness * appearance.condition div wholeCondition
  of overallRating: appearance.rating

