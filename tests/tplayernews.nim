## What the days bring to the players of people, against the original: injuries, bans, contracts,
## wishes and loans, with all their pages.

import eventful_days, suites

suite "news about players":
  test "bring people the same news in January":
    compareDays(findState("1998-01"), 13 .. 19, varyAll)
  test "bring people the same news in July":
    compareDays(findState("1998-07"), 13 .. 19, varyAll)
  test "bring people the same news in June":
    compareDays(findState("1998-06"), 1 .. 5, varyAll)
