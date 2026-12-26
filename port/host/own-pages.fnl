;; own-pages.fnl -- The original's routines that the port does itself.
;;
;; Each gets the machine and the registers from the start of the routine, and returns its result. It
;; turns the original's numbers into words, and the answer back into numbers.

(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local memory (require :host.memory))
(local page-display (require :host.page-display))
(local search-bridge (require :host.search-bridge))
(local selection-bridge (require :host.selection-bridge))
(local squad-bridge (require :host.squad-bridge))
(local tactics-bridge (require :host.tactics-bridge))
(local transfers-bridge (require :host.transfers-bridge))
(local team-choice (require :ui.team-choice))

(local choose-team 0x753A0)
(local show-squad 0x76154)
(local show-tactics 0x6CBDC)
(local transfer-menu 0x12194)
(local month-transfers 0x8EA00)
(local latest-transfers 0x8F570)
(local team-transfers 0x8FC54)
(local search 0x903C0)
(local choose-players 0x704A0)
(local get-random 0x1E3C8)
(local wasted-range 5)
(local team-kinds [:vacant :represented :national :under-21 :top-european :other-european
                   :rest-of-world :non-league :human])       ; the original counts them from 0
(local only-clubs 0)
(local only-national 1)
(local none 0xFFFF)
(local most-managers 400)
(local most-humans 16)

(fn get-kind-number [wanted]
  "How the original counts a kind of team."
  (accumulate [?number nil i kind (ipairs team-kinds)]
    (if (= kind wanted) (- i 1) ?number)))

(fn read-team-request [{:memory guest} {: eax : ebx : edx} game]
  "What the original asks for: `eax` is the address of the kind; `edx` which teams only; and `ebx` a
team to leave out, or for a new manager his number."
  (let [kind (. team-kinds (+ 1 (. guest.bytes eax)))
        only (% edx 0x100)
        number (% ebx 0x10000)
        room? (and (< (length game.managers) most-managers) (< (length game.humans) most-humans))]
    {: kind
     :only (if (= only only-clubs) :club (= only only-national) :national)
     :except (when (and (not= kind :vacant) (not= number none)) (+ number 1))
     :player (when (and (= kind :vacant) room?) number)}))

(fn answer-team-choice [machine registers]
  "Let the player choose a team."
  (machine:call get-random {:eax wasted-range})      ; or everything random would change after it
  (let [game (live-game.read machine.memory)
        request (read-team-request machine registers game)
        (?team kind) (team-choice.choose game request (page-display.make-display machine))]
    (set (. machine.memory.bytes registers.eax) (get-kind-number kind))
    (if ?team (- ?team 1) -1)))

{:routines {choose-team answer-team-choice
            show-squad squad-bridge.show
            show-tactics tactics-bridge.show
            transfer-menu transfers-bridge.show-menu
            month-transfers transfers-bridge.show-months
            latest-transfers transfers-bridge.show-latest
            team-transfers transfers-bridge.show-team
            search search-bridge.show
            choose-players selection-bridge.choose}}
