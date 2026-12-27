## What a board tells its manager about results, the table, money and the ground.

import std/[options, strutils]
import ../sim/[games, teams]
import display, money, names

const
  boardMessage = "Board Message"
  associationMessage = "FA Message"

func titleFor(game: Game; team: ClubId): string =
  if game.isNational(team): associationMessage else: boardMessage

func commentOnResult*(game: Game; team: ClubId; change: int; match: string): Option[Message] =
  ## A match that changed what the board thinks of its manager. Of small changes it says nothing.
  const smallest = 200
  if change in -smallest ..< smallest: return
  let quality = if change < -600: "an abysmal"
                elif change < -400: "a very poor"
                elif change < -smallest: "a poor"
                elif change < 400: "a good"
                elif change < 600: "a very good"
                else: "a superb"
  some(Message(team: team, title: game.titleFor(team),
               text: "The $1 was $2 result." % [match, quality]))

func commentOnEvent*(game: Game; team: ClubId; change: int; event: string): Option[Message] =
  ## The same about something that a team has reached or missed.
  let mood = if change < -2500: "extremely disappointed"
             elif change < -1000: "very disappointed"
             elif change < -500: "disappointed"
             elif change < 500: return
             elif change < 1000: "pleased"
             elif change < 2500: "very pleased"
             else: "delighted"
  some(Message(team: team, title: game.titleFor(team), text: "We are $1 at $2." % [mood, event]))

func commentOnPosition*(team: ClubId; confidence: int): Option[Message] =
  ## The place in the table now and then, unless the board is neither content nor worried.
  let mood = if confidence < 2500: "are very disappointed with the current"
             elif confidence < 3500: "expect a much higher"
             elif confidence < 4500: "expect a higher"
             elif confidence < 5500: return
             elif confidence < 6500: "are satisfied with the current"
             elif confidence < 7500: "are pleased with the current"
             elif confidence < 8500: "are very pleased with the current"
             else: "are delighted with the current"
  some(Message(team: team, title: boardMessage, text: "We $1 league position." % mood))

func tellGift*(team: ClubId; gift, budget: float): Message =
  ## Somebody has given the club money.
  let rest = if budget > 0:
    "There is now $1 available to buy new players." % shortenMoney(budget)
  else: "However, there is still no money available for buying new players."
  Message(team: team, title: boardMessage,
          text: "$1 cash has been injected into the club. $2" % [describeMoney(gift), rest])

func tellNewSeats*(team: ClubId; seats: int; cost: float; capacity: int): Message =
  Message(team: team, title: "Increase in Ground Capacity",
          text: ("Due to an expected increase in our attendances, the board has decided to build " &
            "$1 new seats, at a cost of $2. This will result in a new ground capacity of $3 for " &
            "the start of the new season.") % [$seats, describeMoney(cost), $capacity])

func tellRetirement*(game: Game; team: ClubId): Message =
  ## A manager stops for good.
  let club = game.clubs[team]
  let manager = game.managers[club.manager.get]
  Message(team: team, title: manager.secondName & " Retires",
          text: ("$1 has resigned from his job as $2 manager, and retired from football. " &
            "$3 are now looking for a new manager.") % [
              manager.fullName, club.englishLongName, club.englishShortName])
