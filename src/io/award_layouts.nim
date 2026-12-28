## Where the original keeps the awards of seasons and months.
##
## Of the people who won them it has only the names, as numbers in its list of all names.

import ../sim/games
import ../sim/competitions/awards

type WinnerPlace* = object
  ## Where in the awards of a season somebody is who won one.
  firstName*, secondName*, club*: int

const
  annualAwardsSize* = 0x685
  seasonPlace* = 0 ## counted from 1900, and 0 if there were no awards
  europeanPlace* = WinnerPlace(firstName: 0x1, secondName: 0x5, club: 0x9)
  playersAt: array[PlayerAward, int] = [0xD, 0x9D, 0x12D] ## for each country the first names, then
                                        ## all the other names, then the clubs
  namesOfAward = 0x30
  divisionsAt = 0x1BD
  divisionSize = 0x19
  fairPlayAt = 0x66D
  divisionsOfCountry = 4 ## there is room for so many
  countriesOfMonth = 12
  awardsOfMonth = 4 * divisionsOfCountry * countriesOfMonth

func numberOf(country: Country): int = awardOrder.find(country)

func placeOf(country: Country; division: int): int =
  divisionsAt + divisionSize * (divisionsOfCountry * country.numberOf + division)

func playerPlace*(country: Country; award: PlayerAward): WinnerPlace =
  let first = playersAt[award] + 4 * country.numberOf
  WinnerPlace(firstName: first, secondName: first + namesOfAward, club: first + 2 * namesOfAward)

func goalsPlace*(country: Country; division: int): int = country.placeOf(division)
  ## Where the goals of the top scorer are.

func scorerPlace*(country: Country; division: int): WinnerPlace =
  let start = country.placeOf(division)
  WinnerPlace(firstName: start + 1, secondName: start + 5, club: start + 9)

func managerPlace*(country: Country; division: int): WinnerPlace =
  let start = country.placeOf(division)
  WinnerPlace(firstName: start + 13, secondName: start + 17, club: start + 21)

func fairPlayPlace*(country: Country): int = fairPlayAt + 2 * country.numberOf

func monthlyPlace*(month: int; country: Country; division: int): int =
  ## Where the manager of a month is, and 2 bytes further his club.
  (month - 1) * awardsOfMonth + 4 * (divisionsOfCountry * country.numberOf + division)
