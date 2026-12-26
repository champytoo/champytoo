;; availability.fnl -- What keeps a player from the next match, or may take him from his club.

(local calendar (require :sim.calendar))
(local squad (require :sim.squad))
(local teams (require :sim.teams))

(local transfer-statuses [:for-sale :wants-to-leave :for-loan])
(local wanted-anyway 5)           ; the status in which it does not matter who wants him
(local contract-warning 4)        ; months before a contract ends
(local anyone 16)                 ; so many foreigners are no limit

(fn permitted? [game number player]
  "May he work in the country of this team?"
  (or player.work-permit (teams.national? game number)))

(fn check-national-player [game number place rules]
  "The same for a national team, whose players may be needed by their clubs."
  (when (and (not (rules.away-with-country? place)) (<= place game.player-count)
             (rules.country-plays-soon? number))
    :needed-by-club))

(fn check-match [game number place ?match rules]
  "Why the rules of the next match keep a player of this team out of it, or nil."
  (when ?match
    (let [club? (not (teams.national? game number))
          competition (. game.competitions ?match.competition)]
      (or (and club? (rules.get-cup-bar place number ?match.competition))
          (when (rules.suspended? place ?match.competition) :suspended)
          (when (and club? (< competition.foreigners anyone)
                     (rules.foreign? place number competition))
            :foreign)))))

(fn check-future [game number place rules]
  "Whether a player may leave the club soon, or nil."
  (let [player (. game.players place)
        ending? (and (<= place game.player-count)
                     (< (calendar.count-months game.today player.contract-ends)
                        contract-warning))]
    (if (squad.borrowed? game number player) nil
        (rules.has-bid? place) :bid
        (and (not= player.transfer-status wanted-anyway) (rules.wanted? place)) :wanted
        (. transfer-statuses player.transfer-status) (. transfer-statuses player.transfer-status)
        (or player.contract-over ending?) :contract-ends
        (rules.unhappy? place) :unhappy)))

(fn check [game number place ?match rules]
  "The first thing to know about the player at `place` before the next match of a team, or nil.
`rules` are the questions that only the original can answer so far."
  (let [player (. game.players place)
        national? (teams.national? game number)]
    (if (not (permitted? game number player)) :no-permit
        (not= 0 player.days-injured) :injured
        (and (not national?) (rules.away-with-country? place)) :with-country
        (or (and national? (check-national-player game number place rules))
            (check-match game number place ?match rules)
            (when (not national?) (check-future game number place rules))))))

{: permitted? : check}
