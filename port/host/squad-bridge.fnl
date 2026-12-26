;; squad-bridge.fnl -- Let the port's page of a team stand in for the original's.

(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local page-display (require :host.page-display))
(local rules (require :sim.squad))
(local squad-page (require :mode.squad))
(local squad-rules (require :host.squad-rules))
(local text (require :io.text))
(local memory (require :host.memory))

(local open-clubs 0xA44964)            ; how many pages of teams are open
(local open-competitions 0xA4495E)
(local most-competitions 2)
(local fill-squad 0x65DB0)             ; makes up players for a team that has too few
(local empty-squad 0x669CC)            ; and takes them away
(local pick-photo 0x79834)
(local load-history 0x3C65C)           ; of a player, for the current slot
(local note-season 0x659AC)            ; keeps what he did so far this season
(local count-season 0x65C80)           ; adds up what he did for one club
(local every-competition -1)
(local slot 0xA44977)
(local marks {:start 0x1F3E08 :step 0x168})
(local no-text 0xEC420)
(local second-text 128)
(local vanished "No details are available since they no longer exist!")
(local message-page 0x154A4)
(local team-message-page 0x797B0)
(local report-page 0x20868)
(local load-report 0x3BDF4)
(local match-facts {:start 0xA42B1C :size 0x887})     ; of the match shown or played

(local pages {:squad 0x76154 :general 0x79174 :transfers 0x8FC54 :tactics 0x6CBDC
              :competition 0x2FC94 :fixtures 0x3E224 :table 0x68750 :print 0x78940
              :choose-manager 0x4DD34 :application 0x51C2C :no-manager 0x15EB0})

(fn put-text [machine words ?offset]
  "Leave a text for the original, and return its address. A second one needs an offset."
  (let [address (+ layout.text (or ?offset 0))]
    (memory.write-string machine.memory address (.. (text.encode words) "\0"))
    address))

(fn read-byte [machine address]
  "The byte at a listing address."
  (. machine.memory.bytes (+ address layout.slide)))

(fn with-own-season [machine game team place action]
  "Do something while a player who is lent out has the numbers of his season for this team."
  (if (not (rules.lent-out? game team (. game.players place))) (action)
      (let [player (. game.players place)
            count (fn [club]
                    (machine:call count-season {:eax (- place 1) :edx (- club 1)
                                                :ebx every-competition})
                    (set (. game.players place) nil))]       ; to be read again
        (machine:call load-history {:eax (read-byte machine slot) :edx (- place 1)})
        (machine:call note-season {:eax (- place 1) :edx 0 :ebx 0} 0 0 0 0)
        (count player.club)
        (let [result (action)]
          (count player.loan-club)
          result))))

(fn store-marks [machine count marked]
  "Mark these players, and none of the others that exist."
  (for [i 1 count]
    (set (. machine.memory.bytes (+ marks.start layout.slide (* marks.step (- i 1))))
         (if (. marked i) 1 0))))

(fn show-report [machine number]
  "Show the page of an earlier match, and bring back the facts of the current one after it."
  (let [{:memory guest} machine
        at (+ match-facts.start layout.slide)
        kept (memory.read-string guest at match-facts.size)]
    (machine:call load-report {:eax (read-byte machine slot) :edx (- number 1)})
    (machine:call report-page {:eax (+ no-text layout.slide)})
    (memory.write-string guest at kept)))

(fn show-message [machine team words]
  "Show a message on a page with the name of the team."
  (machine:call team-message-page {:eax (- team 1) :edx (+ no-text layout.slide)
                                   :ebx (put-text machine words) :ecx 1}))

(fn apply-for-job [machine game team]
  "Let one of the people who play ask the team for the job of its manager."
  (if (= 0 (length game.humans)) (machine:call pages.no-manager {})
      (let [manager (bit.arshift (bit.lshift (machine:call pages.choose-manager {}) 16) 16)]
        (when (<= 0 manager)
          (machine:call pages.application {:eax manager :edx (- team 1)})))))

(fn list-pages [machine read-game]
  "A function for each page of the original that can follow."
  (let [open (fn [name] (fn [number] (machine:call (. pages name) {:eax (- number 1)})))]
    {:squad (open :squad)
     :general (open :general)
     :transfers (open :transfers)
     :fixtures (open :fixtures)
     :competition (open :competition)
     :print (open :print)
     :tactics (fn [team] (machine:call pages.tactics {:eax (- team 1) :edx 0 :ebx 0}))
     :table (fn [competition team]
              (machine:call pages.table {:eax (- competition 1) :edx (- team 1)}))
     :report (fn [number] (show-report machine number))
     :message (fn [team words] (show-message machine team words))
     :application (fn [team] (apply-for-job machine (read-game) team))}))

(fn make-actions [machine]
  "What `mode/squad.fnl` needs from the game."
  (let [{:memory guest} machine
        read-game (fn [] (live-game.read guest))
        {: today :player-count count} (read-game)
        answers (squad-rules.make-rules machine today)]
    (set answers.with-own-season (fn [...] (with-own-season machine ...)))
    (set answers.competition-open?
         (fn [] (< (read-byte machine open-competitions) most-competitions)))
    {: read-game
     : answers
     :store {:squad (fn [team club] (live-game.write guest :clubs team club))
             :marks (fn [marked] (store-marks machine count marked))}
     :choose-photo (fn [team]
                     (when (not (. (read-game) :clubs team :playing))
                       (machine:call pick-photo {:eax (- team 1)})))
     :open (list-pages machine read-game)}))

(fn count-page [machine step]
  "Note that one more page of a team is open, or one less."
  (let [address (+ open-clubs layout.slide)
        {: bytes} machine.memory]
    (set (. bytes address) (+ (. bytes address) step))))

(fn show-team [machine team playing?]
  "Show the page. If the team is not in a match now, it has a full squad meanwhile."
  (count-page machine 1)
  (when (not playing?) (machine:call fill-squad {:eax (- team 1) :edx 0}))
  (squad-page.run team (make-actions machine) (page-display.make-display machine))
  (when (not (. (live-game.read machine.memory) :clubs team :playing))
    (machine:call empty-squad {:eax (- team 1)}))
  (count-page machine -1))

(fn show [machine registers]
  "The page of the team whose number is in `eax`, for as long as the player looks at it."
  (let [team (+ 1 (% registers.eax 0x10000))
        club (. (live-game.read machine.memory) :clubs team)]
    (if (= club.nation :defunct)
        (machine:call message-page {:eax (put-text machine club.english-long-name)
                                    :edx (+ no-text layout.slide)
                                    :ebx (put-text machine vanished second-text) :ecx 1})
        (show-team machine team club.playing))
    0))

{: show}
