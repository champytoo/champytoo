;; substitution.fnl -- Bring a player on for another during a match.
;;
;; `live-match` is the match as `host/live-match.fnl` reads it. A side is `:home` or `:away`.

(local lineups (require :sim.lineup))

(local half-time 45)
(local counters {:home {:on :home-substitutions :off :home-replaced}
                 :away {:on :away-substitutions :off :away-replaced}})

(fn on-pitch? [{: status}]
  "Is the player on the pitch, or lies there injured?"
  (or (= status :injured) (= status :playing) (= status :came-on)))

(fn sort-out [{: entries} shirt other]
  "Which of two shirts comes on and which goes off, in whatever order they are given; or nothing."
  (let [(entry other-entry) (values (. entries shirt) (. entries other))]
    (if (and (= entry.status :bench) (on-pitch? other-entry)) (values shirt other)
        (and (= other-entry.status :bench) (on-pitch? entry)) (values other shirt))))

(fn get-minute [{: minute : half}]
  "The minute to note down. What happens after the first 45 counts as the 45th."
  (if (= half 1) (math.min minute half-time) minute))

(fn any-left? [live-match side competition]
  "May the team still bring someone on?"
  (< (. live-match (. counters side :on)) competition.most-substitutions))

(fn substitute [lineup live-match side coming leaving]
  "Bring one shirt on for another, who leaves him his place."
  (let [minute (get-minute live-match)
        (comes goes) (values (. lineup.entries coming) (. lineup.entries leaving))]
    (set comes.status :came-on)
    (set comes.minute-on minute)
    (set goes.status (if (= goes.status :injured) :carried-off :replaced))
    (set goes.minute-off minute)
    (each [_ counter (pairs (. counters side))]
      (set (. live-match counter) (+ (. live-match counter) 1)))
    (lineups.swap-places lineup.club coming leaving)))

{: sort-out : any-left? : substitute}
