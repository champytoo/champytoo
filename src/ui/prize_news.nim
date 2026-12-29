## Telling a team about money that it has won.

import ../sim/games
import ../sim/competitions/prizes
import display, languages, money, round_names, wording

func tellPrize*(game: Game; team: ClubId; prize: Prize): Message =
  ## What was won, and with what.
  let id = prize.competition
  let (name, competition) = (game.clubs[team].englishLongName, game.competitions[id].name)
  let amount = describeMoney(prize.amount)
  let text = case prize.reason
    of reachedRound:
      tr("{team} have been awarded {amount} for reaching the {round}.", team = name,
         amount = amount, round = game.nameRound(id, prize.round, fullStageForm))
    of wonPoints:
      trCount(prize.points,
        "{team} have been awarded {amount} for the point gained in today's {round} match.",
        "{team} have been awarded {amount} for the {points} points gained in today's {round} " &
          "match.", team = name, amount = amount, points = spell(prize.points),
        round = game.nameRound(id, prize.matchRound, fullForm))
    of finishedAt:
      tr("{team} have been awarded {amount} for finishing {place} in the {competition}.",
         team = name, amount = amount, place = ordinal(prize.place), competition = competition)
    of sharedTitle: tr("{team} have been awarded {amount} for sharing the {competition}.",
                       team = name, amount = amount, competition = competition)
    of wonTitle: tr("{team} have been awarded {amount} for winning the {competition}.",
                    team = name, amount = amount, competition = competition)
  Message(team: team, title: tr"Prize Money", text: text)
