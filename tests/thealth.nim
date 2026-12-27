## How the port lets days go by for the health of players, against the original's way.

import eventful_days, states, suites

suite "days for the health of the players":
  test "are the original's in the summer":
    compareDays(mainMenu.makePath, 1 .. daysPerMonth, varyPlayers)
  test "are the original's in the middle of a season":
    compareDays(findState("1998-02"), 1 .. daysPerMonth, varyPlayers)
  test "are the original's while national teams play":
    compareDays(findState("1998-06"), 1 .. daysPerMonth, varyPlayers)
