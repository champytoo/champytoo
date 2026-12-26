;; team-choice.fnl -- The port's page for choosing a team against the original's.
;;
;;     luajit port/test/run.lua team-choice
;;
;; Both machines get the same request and the same clicks. After each the page, the controls and the
;; state of the random numbers have to be equal, and in the end all memory.

(local ffi (require :ffi))
(local compare (require :test.compare))
(local controls (require :host.controls))
(local driver (require :test.driver))
(local layout (require :host.layout))
(local machine (require :host.machine))
(local memory (require :host.memory))
(local setup (require :test.setup))
(local snapshot (require :host.snapshot))
(local states (require :test.states))
(local video (require :host.video))

(local choose-team 0x753A0)
(local kind-address (+ layout.heap 0x2F00000))    ; where the original has nothing
(local nothing 0xFFFFFFFF)
(local page (+ layout.slide 0xA47702))
(local controls-table (+ layout.slide 0xA0606C))
(local controls-size 3300)
(local first-kind-control 80)
(local kind-count 7)
(local second-page-control 51)
(local done-control 99)
(local squad-control 2)                           ; in the main menu
(local arsenal 592)                               ; counted from 0
(local some-player-number 1)
(local played (+ layout.slide 0xA448FB))
(local country-count 9)
(local most-countries 3)                          ; that the game lets be played at once
(local division-codes (+ layout.slide 0xA44904))
(local division-code-count 79)
(local division-count 24)
(local clubs (+ layout.slide 0x585260))
(local club-size 0x5BA)
(local manager-at 0x25)
(local england 755)
(local human-teams 8)                             ; the kind that no button is for
(local holiday (+ layout.slide 0x18CDC2))

;; What differs because the port does not use it: the original's notes on its last box and grid, the
;; text for the printer, the ring of texts being put together, and the host's place for texts.
(local scratch [[0xA3AF7C 0x26] [0xA06D50 0x194] [0x8BCEA0 10000] [0x8BF998 0x1F40] [0xA4497D 1]
                [(- layout.text layout.slide) 0x100]])

(fn same-bytes? [one other start size]
  "Do the two machines agree on a stretch of memory?"
  (= 0 (ffi.C.memcmp (+ one.memory.bytes start) (+ other.memory.bytes start) size)))

(fn find-pixel [one other]
  "The first place where the pages differ."
  (faccumulate [?found nil i 0 (- video.picture-size 1) &until ?found]
    (when (not= (. one.memory.bytes (+ page i)) (. other.memory.bytes (+ page i)))
      (string.format "%d,%d" (% i video.width) (math.floor (/ i video.width))))))

(fn compare-pages [one other where]
  "Raise unless both show the same page."
  (when (not (same-bytes? one other page video.picture-size))
    (error (.. where ": the page differs at " (find-pixel one other)) 0))
  (when (not (same-bytes? one other controls-table controls-size))
    (error (.. where ": other controls") 0)))

(fn make-pair [?prepare]
  "The original and the port in the same state, which `?prepare` may change."
  (let [pair [(states.restore :main {:original-pages? true}) (states.restore :main)]]
    (each [_ game (ipairs pair)] (when ?prepare (?prepare game.memory.bytes)))
    pair))

(fn ask [pair kind only except]
  "Ask both for a team, and return how that goes on: a page or an answer, for each."
  (icollect [_ game (ipairs pair)]
    (do (set (. game.memory.bytes kind-address) kind)
        (set game.answer nil)
        (machine.start game (fn []
                              (set game.answer
                                   (machine.call game choose-team
                                                 {:eax kind-address :edx only :ebx except})))))))

(fn compare-answers [[one other] endings where]
  "Raise unless both have answered the same, or both wait on the same page; true for an answer."
  (each [_ {: reason : message} (ipairs endings)]
    (assert (or (= reason :asked) (= reason :returned)) (.. where ": " (or message ""))))
  (let [(answer own-answer) (values (?. one.answer) (?. other.answer))]
    (assert (= (. endings 1 :reason) (. endings 2 :reason)) (.. where ": only one has answered"))
    (if answer
        (do (assert (= (bit.band answer 0xFFFF) (bit.band own-answer 0xFFFF))
                    (.. where ": other answers"))
            (assert (same-bytes? one other kind-address 1) (.. where ": other kinds")))
        (compare-pages one other where))
    (not= nil answer)))

(fn press [pair number]
  "Click a control in both."
  (icollect [_ game (ipairs pair)]
    (let [(ok? message) (pcall driver.press game number)]
      (if ok? {:reason :asked}
          game.answer {:reason :returned}
          {:reason :failed : message}))))

(fn has-control? [[one] wanted]
  "Is there a control with this number?"
  (accumulate [found? false _ {: number} (ipairs (controls.list-controls one.memory))]
    (or found? (= number wanted))))

(fn follow-request [pair kind only except where]
  "Ask for a team, look at the second page of the list, and choose the last team on it."
  (let [where (string.format "%s: kind %d only %d except %d" where kind (bit.tobit only)
                             (bit.tobit except))]
    (var answered? (compare-answers pair (ask pair kind only except) where))
    (when (and (not answered?) (has-control? pair second-page-control))
      (compare-answers pair (press pair second-page-control) (.. where ", second page")))
    (when (not answered?)
      (let [names (icollect [_ {: number} (ipairs (controls.list-controls (. pair 1 :memory)))]
                    (when (< number second-page-control) number))
            last-name (accumulate [last nil _ number (ipairs names)]
                        (if (< number 45) number last))]
        (assert (compare-answers pair (press pair last-name) (.. where ", a team"))
                "choosing a team is no answer")))))

(fn check-requests [pair where]
  "All that the original's own pages ask for."
  (each [_ [only except] (ipairs [[nothing nothing] [0 arsenal] [1 arsenal] [1 nothing]])]
    (follow-request pair 1 only except where))
  (follow-request pair 0 nothing some-player-number where))

(fn check-kinds [pair where]
  "Go through the buttons for the kinds of teams, and leave."
  (compare-answers pair (ask pair 1 nothing nothing) where)
  (for [i 0 (- kind-count 1)]
    (compare-answers pair (press pair (+ first-kind-control i)) (.. where ", button " i))
    (when (has-control? pair second-page-control)
      (compare-answers pair (press pair second-page-control)
                       (.. where ", second page of button " i))))
  (assert (compare-answers pair (press pair done-control) (.. where ", done"))
          "leaving is no answer"))

(fn play-others [bytes first]
  "Pretend that the countries from number `first` on are played, each with some divisions."
  (for [i 0 (- country-count 1)]
    (set (. bytes (+ played i)) (if (<= first i (+ first most-countries -1)) 1 0)))
  (for [i 0 (- division-code-count 1)]
    (set (. bytes (+ division-codes i)) (% i division-count))))

(fn go-on-holiday [bytes]
  "Leave the team to the computer."
  (set (. bytes holiday) 1))

(fn lead-england [bytes]
  "Let the manager of Arsenal have the national team too."
  (for [i manager-at (+ manager-at 1)]
    (set (. bytes (+ clubs (* england club-size) i))
         (. bytes (+ clubs (* arsenal club-size) i)))))

(fn check-snapshot []
  "Going on from a snapshot of this page shows it again, and it leads to the same squad."
  (let [path (.. (setup.make-folder) "/snapshot")
        game (states.restore :main)
        other (driver.attach (setup.make-game))]
    (driver.press game squad-control)
    (snapshot.save game path)
    (snapshot.restore other path)
    (driver.continue other)
    (compare-pages game other "after going on")
    (each [_ either (ipairs [game other])] (driver.press either 0))
    (compare-pages game other "the squad after going on")))

(fn run []
  "Go through it all."
  (let [pair (make-pair)
        [one other] pair]
    (check-kinds pair "England")
    (check-requests pair "England")
    (table.insert scratch (compare.find-stack one))
    (compare.compare-memory one other scratch))
  (for [first 0 (- country-count 1) most-countries]
    (check-kinds (make-pair (fn [bytes] (play-others bytes first))) (.. "countries from " first)))
  (check-requests (make-pair go-on-holiday) "on holiday")
  (let [pair (make-pair lead-england)]
    (check-kinds pair "leading England")
    (follow-request pair human-teams nothing nothing "leading England"))
  (check-snapshot))

{: run}
