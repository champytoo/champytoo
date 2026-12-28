## What people are told at the end of a season, and what they see while they wait for the next one.

import ../sim/[amounts, games]
import ../sim/clubs/[club_years, finances]
import display, money, months, names, notices

func describeRetirement*(player: Player; team: ClubId; today: Date): Message =
  ## The page about a player who stops playing.
  let reason = if player.endsCareer: " following a long term injury" else: ""
  Message(team: team, title: "Squad News",
          text: player.fullName & " has retired from professional football at the age of " &
                $player.age(today) & reason & ".")

func describeGift*(club: Club; id: ClubId; gift: float): Message =
  ## The page about money that a club got from its owners.
  let funds = club.countFunds
  let rest =
    if funds > 0: " There is now " & describePrice(funds) & " available to buy new players."
    else: " However, there is still no money available for buying new players."
  Message(team: id, title: "Board Message",
          text: describeMoney(gift) & " cash has been injected into the club." & rest)

func describeGrowth*(club: Club; id: ClubId; growth: Growth): Message =
  ## The page about new seats.
  Message(team: id, title: "Increase in Ground Capacity",
          text: "Due to an expected increase in our attendances, the board has decided to build " &
                $growth.seats & " new seats, at a cost of " &
                describeMoney(roundDown(growth.cost)) &
                ". This will result in a new ground capacity of " & $club.capacity &
                " for the start of the new season.")

func describeSeasonEnd*(season: int; work: string): Message =
  ## The page for the time that a part of the work takes.
  Message(heading: gameName, title: "End of season " & describeSeason(season), text: work,
          isLine: true)
