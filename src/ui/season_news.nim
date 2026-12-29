## What people are told at the end of a season, and what they see while they wait for the next one.

import ../sim/[amounts, games]
import ../sim/clubs/[club_years, finances]
import display, languages, money, months, names, notices

func describeRetirement*(player: Player; team: ClubId; today: Date): Message =
  ## The page about a player who stops playing.
  let (name, age) = (player.fullName, player.age(today))
  let text = if player.endsCareer:
    tr("{player} has retired from professional football at the age of {age} following a long " &
       "term injury.", player = name, age = age)
  else: tr("{player} has retired from professional football at the age of {age}.", player = name,
           age = age)
  Message(team: team, title: tr"Squad News", text: text)

func describeGift*(club: Club; id: ClubId; gift: float): Message =
  ## The page about money that a club got from its owners.
  let funds = club.countFunds
  let rest =
    if funds > 0: tr("There is now {funds} available to buy new players.",
                     funds = describePrice(funds))
    else: tr"However, there is still no money available for buying new players."
  Message(team: id, title: tr"Board Message",
          text: tr("{amount} cash has been injected into the club.",
                   amount = describeMoney(gift)) & " " & rest)

func describeGrowth*(club: Club; id: ClubId; growth: Growth): Message =
  ## The page about new seats.
  Message(team: id, title: tr"Increase in Ground Capacity",
          text: tr("Due to an expected increase in our attendances, the board has decided to " &
                   "build {seats} new seats, at a cost of {cost}. This will result in a new " &
                   "ground capacity of {capacity} for the start of the new season.",
                   seats = growth.seats, cost = describeMoney(roundDown(growth.cost)),
                   capacity = club.capacity))

func describeSeasonEnd*(season: int; work: string): Message =
  ## The page for the time that a part of the work takes.
  Message(heading: gameName, text: work, isLine: true,
          title: tr("End of season {season}", season = describeSeason(season)))
