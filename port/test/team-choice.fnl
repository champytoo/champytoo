;; team-choice.fnl -- The port's page for choosing a team against the original's.
;;
;;     luajit port/test/run.lua team-choice
;;
;; Both machines get the same request and the same clicks; see `pages.fnl` for what is compared.

(local controls (require :host.controls))
(local driver (require :test.driver))
(local layout (require :host.layout))
(local pages (require :test.pages))
(local setup (require :test.setup))
(local snapshot (require :host.snapshot))
(local states (require :test.states))

(local choose-team 0x753A0)
(local kind-address (+ layout.heap 0x2F00000))    ; where the original has nothing
(local nothing 0xFFFFFFFF)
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

(fn compare-answers [[one other &as pair] endings where]
  "Raise unless both have answered the same, or both wait on the same page; true for an answer."
  (let [answered? (pages.compare-endings pair endings where)]
    (when answered?
      (assert (= (bit.band one.answer 0xFFFF) (bit.band other.answer 0xFFFF))
              (.. where ": other answers"))
      (assert (pages.same-bytes? one other kind-address 1) (.. where ": other kinds")))
    answered?))

(fn ask [pair kind only except where]
  "Ask both for a team, and compare how that goes on: true for an answer, false for a page."
  (each [_ game (ipairs pair)] (set (. game.memory.bytes kind-address) kind))
  (compare-answers pair (pages.begin pair choose-team {:eax kind-address :edx only :ebx except})
                   where))

(fn press [pair number where]
  "Click a control in both, and compare; true for an answer."
  (compare-answers pair (pages.act pair (fn [game] (driver.press game number))) where))

(fn has-control? [[one] wanted]
  "Is there a control with this number?"
  (driver.has-control? one wanted))

(fn follow-request [pair kind only except where]
  "Ask for a team, look at the second page of the list, and choose the last team on it."
  (let [where (string.format "%s: kind %d only %d except %d" where kind (bit.tobit only)
                             (bit.tobit except))]
    (var answered? (ask pair kind only except where))
    (when (and (not answered?) (has-control? pair second-page-control))
      (press pair second-page-control (.. where ", second page")))
    (when (not answered?)
      (let [names (icollect [_ {: number} (ipairs (controls.list-controls (. pair 1 :memory)))]
                    (when (< number second-page-control) number))
            last-name (accumulate [last nil _ number (ipairs names)]
                        (if (< number 45) number last))]
        (assert (press pair last-name (.. where ", a team"))
                "choosing a team is no answer")))))

(fn check-requests [pair where]
  "All that the original's own pages ask for."
  (each [_ [only except] (ipairs [[nothing nothing] [0 arsenal] [1 arsenal] [1 nothing]])]
    (follow-request pair 1 only except where))
  (follow-request pair 0 nothing some-player-number where))

(fn check-kinds [pair where]
  "Go through the buttons for the kinds of teams, and leave."
  (ask pair 1 nothing nothing where)
  (for [i 0 (- kind-count 1)]
    (press pair (+ first-kind-control i) (.. where ", button " i))
    (when (has-control? pair second-page-control)
      (press pair second-page-control (.. where ", second page of button " i))))
  (assert (press pair done-control (.. where ", done"))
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
  "Going on from a snapshot of this page shows it again, and it leads to the same squad. Only the
random numbers are others: the page begins again, and draws one when it does."
  (let [path (.. (setup.make-folder) "/snapshot")
        game (states.restore :main)
        other (driver.attach (setup.make-game))]
    (driver.press game squad-control)
    (snapshot.save game path)
    (snapshot.restore other path)
    (driver.continue other)
    (pages.compare-pages [game other] "after going on")
    (each [_ either (ipairs [game other])] (driver.press either 0))
    (pages.compare-pages [game other] "the squad after going on")))

(fn run []
  "Go through it all."
  (let [pair (pages.make-pair :main)]
    (check-kinds pair "England")
    (check-requests pair "England")
    (pages.compare-everything pair))
  (for [first 0 (- country-count 1) most-countries]
    (check-kinds (pages.make-pair :main (fn [bytes] (play-others bytes first)))
                 (.. "countries from " first)))
  (check-requests (pages.make-pair :main go-on-holiday) "on holiday")
  (let [pair (pages.make-pair :main lead-england)]
    (check-kinds pair "leading England")
    (follow-request pair human-teams nothing nothing "leading England"))
  (check-snapshot))

{: run}
