# Ideas for tactics

This page collects ideas for making tactics more interesting. **None of them is in the game, and nothing is decided.**
They go beyond the repair of bugs, as they would change how matches are played.

Each idea was tried in a copy of the code of version 0.9.3, in about six million matches. The [last
chapter](#how-it-was-measured) says how.

All results are in points per match. The average is about 1.42, and **0.1 points per match are about 4 points in a
season** of 38 matches.

## What tactics do today

### Styles

A style only decides how the ball is played:

| Style | To feet | Into space | High | Points |
| --- | --- | --- | --- | --- |
| `Passing Style` | 39% | 39% | 23% | 1.43 |
| `Direct Style` | 8% | 46% | 46% | 1.42 |
| `Long Ball Style` | 33% | 33% | 33% | 1.36 |

`Long Ball Style` costs every team about 3 points per season. The other two are equally good, and it hardly matters
which one a squad gets. So the choice of a style is not much of a choice.

### Formations

Formations matter far more. These are the results of the same squads in each of them:

| Formation | Scored | Conceded | Points |
| --- | --- | --- | --- |
| `3-1-3-3 Formation` | 2.39 | 2.03 | 1.60 |
| `Diamond Formation` | 2.18 | 1.92 | 1.54 |
| `5-3-2 Attacking` | 2.26 | 2.01 | 1.54 |
| `5-3-2 Formation` | 2.17 | 1.94 | 1.52 |
| `Christmas Tree` | 1.96 | 1.75 | 1.52 |
| `4-4-2 Defensive` | 1.95 | 1.79 | 1.49 |
| `4-4-2 Attacking` | 2.24 | 2.08 | 1.48 |
| `Sweeper Defensive` | 2.07 | 1.99 | 1.46 |
| `4-4-2 Formation` | 2.06 | 1.97 | 1.45 |
| `3-5-2 Formation` | 2.33 | 2.27 | 1.44 |
| `4-3-3 Attacking` | 2.17 | 2.12 | 1.43 |
| `3-5-2 Sweeper` | 2.31 | 2.29 | 1.41 |
| `4-3-3 Formation` | 2.03 | 2.15 | 1.35 |
| `5-3-2 Defensive` | 1.70 | 1.85 | 1.31 |
| `All Out Attack` | 2.31 | 2.68 | 1.22 |
| `4-5-1 Defensive` | 1.51 | 1.84 | 1.19 |
| `4-2-4 Attacking` | 2.01 | 2.40 | 1.19 |
| `Counter Attack` | 1.34 | 1.81 | 1.11 |
| `Ultra Defensive` | 1.14 | 1.80 | 0.98 |

- About 24 points per season lie between the best and the worst one.
- Most of the defensive formations score far fewer goals, but hardly concede fewer. The reason is in the rules: the
  strength of a team near its own goal grows very little with the number of defenders.

### Changes during a match

It makes sense to defend a lead, and to attack when you are behind. But today's formations do not reward it. This is
what happens if a team with the `4-4-2 Formation` changes after an hour:

| Score | Change to | Win | Draw | Lose |
| --- | --- | --- | --- | --- |
| One goal up | none | 74% | 21% | 6% |
| | `Ultra Defensive` | 69% | 23% | 8% |
| One goal down | none | 7% | 21% | 72% |
| | `All Out Attack` | 6% | 18% | 75% |
| | `4-2-4 Attacking` | 5% | 18% | 77% |

## Idea 1: choose how much to risk

The player gets a second choice beside the style: **sit back**, **normal** or **all out**. It can be changed at any time
in a match.

- A team that sits back defends better near its own goal and attacks worse.
- A team that goes all out attacks better and defends worse. Both teams score more.

This is what happens if a team changes after an hour:

| Score | Choice | Win | Draw | Lose |
| --- | --- | --- | --- | --- |
| One goal up | normal | 73% | 20% | 7% |
| | sit back | 79% | 18% | 4% |
| | all out | 69% | 22% | 9% |
| Level | normal | 29% | 46% | 26% |
| | sit back | 23% | 55% | 22% |
| | all out | 31% | 37% | 32% |
| One goal down | normal | 6% | 20% | 74% |
| | sit back | 4% | 20% | 76% |
| | all out | 10% | 21% | 69% |

- **It is a real decision.** Over a season, a team that reacts well to the score gains about 2 points. A team that does
  the opposite loses about 2.
- **No choice is best all the time.** A team that sits back or goes all out in every match gets as many points as
  before.
- **Computer teams have to do it too**, or the game only gets easier. If both teams react to the score, the effect is
  gone.

This is the most promising idea, because it gives the player something to do in each match.

## Idea 2: styles that suit a squad

`Long Ball Style` becomes what its name says, and two styles are added. That makes five.

- **Long Ball** (changed): 80% of the balls go high and far forward, and it is a bit more tiring.
- **Possession** (new): 70% of the balls go to feet, often sideways, and it is less tiring.
- **Counter-attack** (new): The team defends deep, and 70% of the balls go into space.

With an average squad, each of them is as good as `Passing Style`. With others it is better or worse:

| Style | Gains | Loses |
| --- | --- | --- |
| Long Ball | tall squads: 0.10 | technical squads: 0.11 |
| Possession | technical squads: 0.07 | tall squads: 0.07, `4-2-4 Attacking`: 0.16 |
| Counter-attack | `Counter Attack`: 0.12, `4-5-1 Defensive`: 0.09 | |

- The squads in these tests were extreme: everybody had 17 in the abilities that matter, and 7 in others. With a
  difference of 13 to 9, nearly all effects were too small to measure.
- **A counter-attack needs care.** When nothing else changes, a team that mostly plays into space gains 0.27, whatever
  squad it has. That is 10 points per season. So the style must cost something too.

The game could say which style suits the squad. Football Manager does that as well.

## Idea 3: let defenders count more

Near its own goal, the strength of a team would grow more with the number of its defenders. In the rules each man there
counts 20, so that a `line` of four has 80. The strength of a defender near his own goal is multiplied by this:

```
today:  line / ((line + 85) / 2)
then:   1 + 0.7 * (line - 80) / 80, but from 0.4 to 2.5
```

| Formation | Conceded today | Conceded then | Points today | Points then |
| --- | --- | --- | --- | --- |
| `Ultra Defensive` | 1.80 | 1.45 | 0.98 | 1.16 |
| `5-3-2 Defensive` | 1.85 | 1.59 | 1.31 | 1.42 |
| `4-4-2 Defensive` | 1.79 | 1.63 | 1.49 | 1.53 |
| `Counter Attack` | 1.81 | 1.61 | 1.11 | 1.17 |
| `4-4-2 Formation` | 1.97 | 1.91 | 1.45 | 1.41 |
| `3-5-2 Formation` | 2.27 | 2.30 | 1.44 | 1.37 |
| `3-1-3-3 Formation` | 2.03 | 1.99 | 1.60 | 1.54 |
| `All Out Attack` | 2.68 | 2.70 | 1.22 | 1.15 |

- **Defensive formations can then hold a lead.** One goal up after an hour, a change to `Ultra Defensive` wins 77% of
  the matches instead of 74%, and loses 4% instead of 6%. `5-3-2 Defensive` and `4-4-2 Defensive` do as well.
- The distance between the best and the worst formation falls from 24 to 15 points per season. We tried 12 of the 19.
- **Attacking formations still do not help a team that is behind.** Idea 1 does that better.
- The factor 0.7 is a compromise. With 0.4 little changes, and with 1 the `3-5-2 Formation` gets too weak.

## What we would leave out

- **Pressing.** It can be balanced, but only by making it very tiring. Even then it costs nothing if the next match is a
  week away. After three days it costs 0.06 in the next match, and after two days 0.11. In later games of this kind,
  many players find that pressing beats everything else.
- **Wing play.** It suits tall squads (+0.07) and not technical ones (-0.07), but mostly because half of its balls go
  high. So it is a weaker Long Ball.
- **Play through the middle.** It made no difference that we could measure.
- **Styles that beat each other**, as in rock, paper, scissors. No style had more than 0.10 over another one. The rules
  do not have such an effect, so we would have to invent it.
- **Harder tackling.** It gains 0.11 for every team, so everybody would choose it.

## Not tried yet

- A team needs some weeks to learn a new style.
- The player sees before a match how the other team plays.

## How to build it

- **All of it is one option for a new game**, and the original's tactics are the default. The comparisons with the
  original then stay as they are.
- The best order is 1, 2, 3. Each step can be played without the next one.
- The texts, and where the choice of risk is on the page, are still open.

### Numbers that worked

These are the values from the tests, in percent of the usual. The strength counts in duels, in the third before the own
goal, the middle one and the last one. The steps say how often the ball goes 0, 1, 2 or 3 rows forward.

| | Feet, space, high | Steps forward | Strength in defense | Strength in attack | Tiredness |
| --- | --- | --- | --- | --- | --- |
| Sit back | as the style | 60, 100, 120, 120 | 124, 103, 78 | 95, 80, 63 | 100 |
| All out | as the style | 100, 100, 100, 100 | 80, 94, 120 | 112, 119, 136 | 100 |
| Long Ball | 8, 12, 80 | 20, 80, 200, 250 | 100, 103, 110 | 100, 100, 100 | 117 |
| Possession | 70, 25, 5 | 180, 130, 50, 20 | 101, 104, 107 | 126, 132, 132 | 70 |
| Counter-attack | 20, 70, 10 | 60, 100, 120, 120 | 115, 91, 70 | 100, 85, 71 | 100 |
| Pressing | 40, 40, 20 | 100, 100, 100, 100 | 87, 108, 127 | 100, 100, 100 | 200 |

## How it was measured

- The teams were those of the Premier League and of the Third Division. Both teams of a match were drawn at random.
- One of them got the style, formation or choice that was tested. Nearly all other teams played as usual.
- The results for a whole season have an error of about 0.01. Those for a kind of squad, for one formation with one
  style, or after a change in a match have an error of 0.02 to 0.03.

Two mistakes are easy to make here, and both make all styles look equal:

- When a team changes its formation in a match, its manager's style comes back. So the tested one has to be set again in
  every minute.
- Players are tired after a match. So all clubs and players have to be as fresh as before when the next match begins.
