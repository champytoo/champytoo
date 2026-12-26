;; selection-bridge.fnl -- Let the port choose a team where the original wants one chosen.

(local live-game (require :host.live-game))
(local live-match (require :host.live-match))
(local selection (require :sim.selection))

(local get-random 0x1E3C8)
(local wishes [:defend-all-out :defend :play :attack :attack-all-out])  ; the original's from 0

(fn choose [machine {: eax : edx : ebx : ecx}]
  "Choose the team of the club `eax`, which is at home if `edx` is 0; `ebx` says whether the match
is on, and `ecx` what the team wants."
  (let [{:memory guest} machine
        game (live-game.read-little guest)
        number (+ 1 (% eax 0x10000))
        low (fn [register] (% register 0x100))]
    (selection.choose game (live-match.read guest)
                      {: number
                       :side (if (= 0 (low edx)) :home :away)
                       :in-match? (not= 0 (low ebx))
                       :wish (. wishes (+ 1 (low ecx)))
                       :draw (fn [limit] (machine:call get-random {:eax limit}))})
    (live-game.write guest :clubs number (. game.clubs number))
    0))

{: choose}
