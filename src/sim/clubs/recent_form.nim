## How a club has done lately.

import ../clubs

func followedBy(form: Form; latest: int): Form =
  result[0] = latest
  for i in 1 .. high(form): result[i] = form[i - 1]

func noteForm*(club: var Club; isAtHome: bool; value: int) =
  ## Put what the latest match was worth before the others, of which the oldest is forgotten.
  if isAtHome: club.homeForm = club.homeForm.followedBy(value)
  else: club.awayForm = club.awayForm.followedBy(value)
  club.recentForm = 0
  for form in [club.homeForm, club.awayForm]:
    for worth in form: club.recentForm += abs(worth)
