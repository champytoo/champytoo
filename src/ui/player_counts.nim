## The numbers about what a player did in a match, and what they mean.

import ../sim/matches/matches

type
  Count* = enum
    ## What the page of one team tells of each player. The first ones are deeds.
    passesMade, passesCompleted, passesToChance, tacklesTried, tacklesWon, tacklesAgainstChance,
    headersTried, headersWon, headersForChance, opponentsPassed, assistsGiven, shotsTried,
    shotsOnTarget, goalsScored, conditionNow, overallRating

const
  headings*: array[Count, string] = ["Pas", "Cmp", "Key", "Tck", "Won", "Key", "Hea", "Won", "Key",
                                    "Rpo", "Ass", "Sh", "On", "Gls", "Con", "Ovr"]
  explanations*: array[Count, tuple[title, text: string]] = [
    passesMade: ("Passes",
      "The total number of passes made by the player during the match."),
    passesCompleted: ("Passes Complete",
      "The number of passes made by the player which reached the player they were " &
      "intended for."),
    passesToChance: ("Key Passes",
      "The number of passes made by the player which created a goalscoring opportunity " &
      "for a team mate."),
    tacklesTried: ("Tackles",
      "The total number of tackles made by the player during the match. For " &
      "goalkeepers, this is the number of interceptions."),
    tacklesWon: ("Tackles Won",
      "The number of tackles made by the player which were successful. For goalkeepers," &
      " this is the number of interceptions."),
    tacklesAgainstChance: ("Key Tackles",
      "The number of tackles made by the player which prevented a goalscoring " &
      "opportunity for the opposition. For goalkeepers, this is the number of " &
      "interceptions."),
    headersTried: ("Headers",
      "The total number of headers made by the player during the match. For " &
      "goalkeepers, this is his handling of high balls."),
    headersWon: ("Headers Won",
      "The number of headers made by the player which were won. For goalkeepers, this " &
      "is his handling of high balls."),
    headersForChance: ("Key Headers",
      "The number of key headers made by the player. These can be defensive or " &
      "attacking headers. For goalkeepers, this is his handling of high balls."),
    opponentsPassed: ("Runs Past Opponents",
      "The number of times a player in possesion took on and beat an opponent."),
    assistsGiven: ("Assists",
      "The number goals created by the player from open play."),
    shotsTried: ("Shots",
      "The number of shots on goal attempted by the player."),
    shotsOnTarget: ("Shots On Target",
      "The number of shots attempted by the player which were on target."),
    goalsScored: ("Goals",
      "The number of goals scored by the player."),
    conditionNow: ("Condition",
      "The player's physical condition. The lower the number, the more tired/unfit the " &
      "player."),
    overallRating: ("Overall Rating",
      "A rating from 1-10 indicating how well the player performed overall. The higher " &
      "the number, the better he performed.")]
  wholeCondition = 10000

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

