## In which competitions a player may play for a new club.

import ../games

type
  Eligibility* = enum
    ## Whether a player may play in a competition.
    isFree, hasPlayed ## for the club where he is now
    isOutThisSeason ## he has played for another club, or came too late
    waitsForQuarterFinal, waitsForNextSeason
  Eligibilities* = array[mostCompetitions, Eligibility] ## for the first competitions
  EuropeanCups* = set[0 .. high(Eligibilities)] ## those in which a club takes part

func isTooLateForSeason*(game: Game): bool =
  ## Is it after the last day on which players may change clubs before the end of a season?
  Date(year: game.season + 1, month: 4, day: 1) < game.today.get

func waitForCup(game: Game; competition: CompetitionId): Eligibility =
  ## What a European competition says about a player who comes now. After the middle of January he
  ## cannot be named for its last rounds any more.
  let today = game.today.get
  if today <= Date(year: game.season, month: 8, day: 1): isFree
  elif Date(year: game.season + 1, month: 1, day: 15) < today or
      competition in game.withoutLateRounds: isOutThisSeason
  else: waitsForQuarterFinal

func changeClub*(game: Game; eligibilities: var Eligibilities; cups: EuropeanCups):
                 seq[CompetitionId] =
  ## A player goes to a club that takes part in some European cups. Returns those in which he cannot
  ## play at once.
  let isTooLate = game.isTooLateForSeason
  result = @[]
  for number, own in eligibilities.mpairs:
    let id = CompetitionId(number)
    let kind = if number < game.competitions.len: game.competitions[id].kind else: league
    if kind == international: continue
    if isTooLate: own = waitsForNextSeason
    elif own == hasPlayed: own = isOutThisSeason
    elif kind == european and number in cups:
      let waiting = game.waitForCup(id)
      if waiting != isFree:
        own = waiting
        result.add id
