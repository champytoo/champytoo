## Who is best in a competition, by what they did there this season.

import ../[games, swap_sorting]

type
  PlayerTable* = enum
    ## What the players are compared by.
    byRating, byGoals, byAssists, byAwards, byDiscipline
  PlayerSeason* = tuple[player: PlayerId, record: PlayingRecord]
  RankedPlayer* = tuple[player: PlayerId, value: int]

const
  fewGames = 3 ## say nothing about how good somebody is
  yellowPoints = 5 ## for the discipline where nobody else counts points
  redPoints = 10

func tooFewGames*(kind: CompetitionKind; leaderGames: int): int =
  ## So many games are too few for an average rating. In a league it depends on how often the leader
  ## of the table has played.
  if kind == league: max(fewGames, leaderGames div 3) else: fewGames

func countDiscipline*(record: PlayingRecord): int =
  ## The points for the cards of a player.
  record.yellowCards * yellowPoints + record.redCards * redPoints

func listOutsideLeagues*(game: Game; kind: CompetitionKind): seq[PlayerSeason] =
  ## What everybody has done for his club in Europe or for his country. Nobody counts the points of
  ## players for these matches. What they do in the cups of a country nobody writes down at all.
  result = @[]
  func total(record: PlayingRecord): PlayingRecord =
    result = record
    result.discipline = record.countDiscipline
  case kind
  of european:
    for id, player in game.players: result.add (id, player.europeanSeason.total)
  of international:
    for id, player in game.players: result.add (id, player.nationalSeason.total)
  of league, domesticCup: discard

func value(record: PlayingRecord; table: PlayerTable; tooFew: int): int =
  ## What a player gets into the table with; 0 for nothing. An average is in hundredths.
  case table
  of byRating: (if record.games > tooFew: record.ratingSum * 100 div record.games else: 0)
  of byGoals: record.goals
  of byAssists: record.assists
  of byAwards: record.bestMan
  of byDiscipline: record.discipline

func rank*(seasons: openArray[PlayerSeason]; table: PlayerTable;
           tooFew: int): seq[RankedPlayer] =
  ## All who have something to show, the best first; or the worst, for the discipline.
  for season in seasons:
    let value = season.record.value(table, tooFew)
    if value != 0: result.add (season.player, value)
  result.sortBySwapping(proc (one, other: RankedPlayer): bool = one.value > other.value)
