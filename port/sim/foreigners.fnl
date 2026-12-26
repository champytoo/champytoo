;; foreigners.fnl -- Which players count as foreigners, for competitions that limit them.

(local teams (require :sim.teams))

(fn foreign? [game player number]
  "Does the player count as a foreigner in this team? Never if he is from the European Union."
  (let [{: nations : clubs} game
        home (. clubs number :nation)
        from player.nation]
    (if (or (teams.national? game number) (. clubs from :in-european-union)) false
        (= home nations.portugal)
        (not (or (= from nations.angola) (= from nations.brazil) (= from nations.mozambique)))
        (or (= home nations.england) (= home nations.scotland)) (not= from nations.jamaica)
        (. clubs home :in-european-union))))

{: foreign?}
