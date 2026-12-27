## What people are told at the end of a season.

import ../sim/games
import display, names

func describeRetirement*(player: Player; team: ClubId; today: Date): Message =
  ## The page about a player who stops playing.
  let reason = if player.endsCareer: " following a long term injury" else: ""
  Message(team: team, title: "Squad News",
          text: player.fullName & " has retired from professional football at the age of " &
                $player.age(today) & reason & ".")
