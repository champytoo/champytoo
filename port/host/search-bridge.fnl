;; search-bridge.fnl -- Let the port's search for players stand in for the original's.
;;
;; `sim/search.fnl` asks these things of the simulation, which still is the original's:
;;
;;     get-age player             in years
;;     estimate-value team number     what a team thinks that he is worth, 0 if he is free
;;     available? team number         can the team have him at all?
;;     would-come? team number        is he interested?
;;     recommend team scout number    `:yes`, `:highly`, or nil if the scout is against it

(local calendar (require :sim.calendar))
(local fraction-call (require :host.fraction-call))
(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local memory (require :host.memory))
(local messages (require :host.messages))
(local page-display (require :host.page-display))
(local record (require :io.record))
(local rules (require :sim.search))
(local search-mode (require :mode.search))
(local skills (require :sim.skills))

(local estimate-value 0x8B8D8)
(local get-funds 0x7B678)
(local check-availability 0x80344)
(local available {0 true 9 true})
(local out-of-reach 1)
(local check-interest 0x80EB0)
(local for-loan 3)                 ; as transfer status
(local interested 0)
(local ask-scout 0x93144)
(local opinions [:yes :highly])
(local check-standing 0x7FFD0)
(local standings {1 :unavailable 6 :bid})
(local anything -1)
(local get-random 0x1E3C8)
(local best-scout 20)
(local whims 256)
(local take-off-shortlist 0x7FCB8)
(local current-team (+ layout.slide 0xA3AF76))

;; The original keeps the last search as long as the program runs. The port's own form of it is in
;; the same place, so that the autosave has it too. The original's begins with 1.
(local last-search (+ layout.slide 0x97F5A0))
(local own-form 2)
(local question-count (length rules.questions))
(local skill-count (length skills.skills))
(local search-layout
       [[:form :u8 0]
        [:usual-place :u8 1]
        [:answers :numbers 2 {:count question-count :step 1 :kind :u8}]
        [:least :numbers 12 {:count skill-count :step 1 :kind :u8}]
        [:most :numbers 31 {:count skill-count :step 1 :kind :u8}]])
(local search-size 50)
(local place-question 6)

(fn as-byte [answer]
  "The signed byte that a routine has returned."
  (bit.arshift (bit.lshift answer 24) 24))

(fn find-place [list wanted]
  "The place of a value in a list."
  (accumulate [?found nil i value (ipairs list)] (if (= value wanted) i ?found)))

(fn recall [{:memory guest}]
  "The criteria of the last search, or nil if there was none."
  (let [{: form : usual-place : answers : least : most}
        (record.read search-layout (memory.read-string guest last-search search-size))]
    (when (= form own-form)
      (let [criteria (rules.reset (. rules.questions place-question :options usual-place))]
        (each [i {: name : options} (ipairs rules.questions)]
          (set (. criteria name) (. options (. answers i))))
        (each [i {: name} (ipairs skills.skills)]
          (set (. criteria.skills name) {:least (. least i) :most (. most i)}))
        criteria))))

(fn remember [{:memory guest} criteria]
  "Keep the criteria for the next search."
  (let [get-limits (fn [side] (icollect [_ {: name} (ipairs skills.skills)]
                                (. criteria.skills name side)))]
    (memory.write-string
      guest last-search
      (record.write search-layout
                    {:bytes (memory.read-string guest last-search search-size)
                     :form own-form
                     :usual-place (find-place (. rules.questions place-question :options)
                                              criteria.usual-place)
                     :answers (icollect [_ {: name : options} (ipairs rules.questions)]
                                (find-place options (. criteria name)))
                     :least (get-limits :least)
                     :most (get-limits :most)}))))

(fn make-answers [machine get-game]
  "What the page and the search ask the original. Teams and players are numbered from 1 here.
`get-game` returns the game as it was read last."
  (let [get-club (fn [number] (- (. (get-game) :players number :club) 1))
        check (fn [team number]
                (as-byte (machine:call check-availability
                                       {:eax (get-club number) :edx (- number 1)
                                        :ebx (- team 1) :ecx 0} 0 0)))]
    {:get-age (fn [{: born}] (calendar.count-years born (. (get-game) :today)))
     :estimate-value (fn [team number]
                       (fraction-call.call machine estimate-value
                                           {:eax (- number 1) :edx 1 :ebx (- team 1)}))
     :get-funds (fn [team] (fraction-call.call machine get-funds {:eax (- team 1)}))
     :available? (fn [team number] (= true (. available (check team number))))
     :would-come? (fn [team number]
                    (let [loan? (= for-loan (. (get-game) :players number :transfer-status))]
                      (= interested (as-byte (machine:call check-interest
                                                           {:eax (- number 1) :edx (- team 1)
                                                            :ebx 0 :ecx (if loan? 1 0)} 0 0)))))
     :recommend (fn [team scout number]
                  (. opinions (as-byte (machine:call ask-scout
                                                     {:eax (- team 1) :edx (- scout 1)
                                                      :ebx (- number 1)}))))
     :get-standing (fn [team number]
                     (let [unavailable? (= out-of-reach (check team number))
                           standing (as-byte (machine:call check-standing
                                                           {:eax (- team 1) :edx (- number 1)
                                                            :ebx anything
                                                            :ecx (get-club number)} 0))]
                       (if unavailable? :unavailable (. standings standing))))}))

(fn hire-scout [machine team scout]
  "Give the team another scout, who is as good as chance will have it."
  (let [{:memory guest} machine
        draw (fn [range] (machine:call get-random {:eax range}))
        skill (+ 1 (draw best-scout))
        club (. (live-game.read guest) :clubs team)]
    (set (. club.scout-skills scout) skill)
    (set (. club.scout-whims scout) (draw whims))
    (live-game.write guest :clubs team club)))

(fn show [machine {: eax : edx}]
  "The search of the team whose number is in `eax`, or with 1 in `edx` its shortlist."
  (let [{:memory guest} machine
        team (+ 1 (% eax 0x10000))
        latest {}
        read-game (fn []
                    (set latest.game (live-game.read guest))
                    latest.game)]
    (memory.write-u16 guest current-team (- team 1))
    (search-mode.run team (not= 0 (% edx 0x100))
                     {: read-game
                      :answers (make-answers machine (fn [] latest.game))
                      :recall (fn [] (recall machine))
                      :remember (fn [criteria] (remember machine criteria))
                      :confirm (fn [...] (messages.ask machine ...))
                      :tell (fn [...] (messages.show machine ...))
                      :type-words (fn [...] (messages.type-words machine ...))
                      :hire-scout (fn [...] (hire-scout machine ...))
                      :forget (fn [team number]
                                (machine:call take-off-shortlist {:eax (- team 1) :edx (- number 1)
                                                                  :ebx 0}))
                      :keep-bug? machine.kept-bugs.wrong-search-ages}
                     (page-display.make-display machine))
    (memory.write-u16 guest current-team 0xFFFF)
    0))

{: show}
