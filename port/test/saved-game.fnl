;; saved-game.fnl -- Read a game that the original saved, and compare it with the database.
;;
;;     luajit port/test/run.lua saved-game
;;
;; Writing it again has to give the same files, byte for byte.

(local database (require :io.database))
(local disk (require :host.disk))
(local saved-game (require :io.saved-game))
(local setup (require :test.setup))
(local states (require :test.states))

(local slot 1)

;; What the original takes over from its database, and how it calls that. It changes most of a
;; player's numbers a little for some players when a game begins, but never for most of them.
(local same-in-players {:reputation :Reputation :consistency :Consistency :technique :Technique})
(local alike-in-players
       {:ability :Ability :potential :Potential :aggression :Aggression
        :big-occasion :Big-Occasion :character :Character :creativity :Creativity
        :determination :Determination :dirtiness :Dirtyness :dribbling :Dribbling :flair :Flair
        :heading :Heading :influence :Influence :injury-proneness "Inj Prone"
        :adaptability :Adaptability :off-the-ball "Off the ball" :pace :Pace :passing :Passing
        :positioning :Positioning :set-pieces "Set Pieces" :shooting :Shooting :stamina :Stamina
        :strength :Strength :tackling :Tackling :goalkeeper :Goalkeeper :sweeper :Sweeper
        :defender :Defence :anchor :Anchor :midfielder :Midfield :support :Support
        :attacker :Attack :right-sided "Right Sided" :left-sided "Left Sided" :central :Central
        :caps :Caps :goals :Goals})
(local same-in-clubs {:reputation :Reputation :league-standard "League Std" :blend :Blend
                      :transfer-record "Transfer Record" :x "X Co-ord" :y "Y Co-ord"
                      :capacity :Capacity :seats :Seating})
(local alike-in-clubs {:following :Following})
(local same-in-managers {:reputation :Reputation :years-in-game "Yrs In Game"
                         :motivation "Motivating Abil" :judgement :Judgement})

(fn get-person-key [{: first-name : second-name}]
  "The whole name, to find a player or manager by."
  (.. first-name "/" second-name))

(fn get-source-person-key [source]
  "The same from a database."
  (.. (. source "First Name") "/" (. source "Second Name")))

(fn get-club-key [{: long-name}]
  "The name to find a club by."
  long-name)

(fn get-source-club-key [source]
  "The same from a database."
  (. source "UK Long Name"))

(fn index-unique [items get-key]
  "The items by their keys, without those that share one."
  (let [index {}]
    (each [_ item (ipairs items)]
      (let [key (get-key item)]
        (set (. index key) (if (= nil (. index key)) item false))))
    index))

(fn count-equal [pairs-of-items field source-field]
  "How many pairs agree on a field, of those whose database sets it."
  (var (equal total) (values 0 0))
  (each [_ [item source] (ipairs pairs-of-items)]
    (let [wanted (. source source-field)]
      (when (and wanted (not= wanted 0))         ; the original chooses a number for a 0
        (set total (+ total 1))
        (when (= wanted (. item field)) (set equal (+ equal 1))))))
  (values equal total))

(fn check-fields [pairs-of-items fields least]
  "Each field has to agree in at least this share of the pairs."
  (each [field source-field (pairs fields)]
    (let [(equal total) (count-equal pairs-of-items field source-field)]
      (assert (and (< 0 total) (<= (* least total) equal))
              (string.format "%s: %d of %d as in the database" field equal total)))))

(fn check-database [items get-key file-name get-source-key same ?alike]
  "Compare the records with those of a database that have the same name."
  (let [data (disk.read-file (.. setup.game-folder "/" file-name))
        sources (index-unique (database.read data) get-source-key)
        found (icollect [key item (pairs (index-unique items get-key))]
                (let [source (. sources key)]
                  (when (and item source) [item source])))]
    (check-fields found same 0.99)
    (check-fields found (or ?alike {}) 0.5)))

(fn find-person [people wanted]
  "The one with this second name whose first name is not needed to tell."
  (accumulate [found nil _ person (ipairs people)]
    (or found (when (= person.second-name wanted) person))))

(fn check-links [{: players : clubs : managers : day : month : year}]
  "Some facts of the summer of 1997 that lead from one list to another."
  (let [bergkamp (find-person players "Bergkamp")
        arsenal (. clubs bergkamp.club)
        wenger (. managers arsenal.manager)]
    (assert (= "Arsenal" arsenal.short-name))
    (assert (= "Holland" (. clubs bergkamp.nation :short-name)))
    (assert (= "18.5.69" (table.concat [bergkamp.born.day bergkamp.born.month
                                        bergkamp.born.year] ".")))
    (assert (= "Arsène Wenger" (.. wenger.first-name " " wenger.second-name)) wenger.first-name)
    (assert (= arsenal (. clubs wenger.club)))
    (assert (= 97 year.number) (.. "the year is " year.number))))

(fn compare-files [written files]
  "Raise at the first file that is not the same."
  (each [name data (pairs written)]
    (assert (= data (. files name)) (.. name " is written differently"))))

(fn check-changing [game read-again]
  "What is changed in the tables is there after writing and reading, and nothing else changes."
  (let [player (find-person game.players "Bergkamp")
        other (find-person game.players "Seaman")
        attacker player.attacker]
    (set player.club nil)
    (set player.first-name "Dénis")
    (set player.support 2)
    (set player.contract-ends {:day 1 :month 2 :year 99})
    (set player.ability 150)
    (let [again (read-again)
          same (find-person again.players "Bergkamp")]
      (assert (= nil same.club))
      (assert (= "Dénis" same.first-name))
      (assert (and (= 2 same.support) (= attacker same.attacker)))
      (assert (and (= 99 same.contract-ends.year) (= 1 same.contract-ends.day)))
      (assert (= 150 same.ability))
      (assert (= other.bytes (. (find-person again.players "Seaman") :bytes))))))

(fn run []
  "Go through it all."
  (let [{:disk {: written-folder}} (states.restore :main)
        files {}
        read-file (fn [name]
                    (set (. files name) (disk.read-file (.. written-folder "/" name)))
                    (. files name))
        game (saved-game.read read-file slot)]
    (compare-files (saved-game.write game slot) files)
    (check-database game.players get-person-key "PLAYERS.DB1" get-source-person-key
                    same-in-players alike-in-players)
    (check-database game.clubs get-club-key "TMDATA.DB1" get-source-club-key
                    same-in-clubs alike-in-clubs)
    (check-database game.managers get-person-key "MGDATA.DB1" get-source-person-key
                    same-in-managers)
    (check-links game)
    (check-changing game (fn []
                           (let [written (saved-game.write game slot)]
                             (saved-game.read #(. written $) slot))))))

{: run}
