;; transfers-bridge.fnl -- Let the port's pages of transfers stand in for the original's.

(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local page-display (require :host.page-display))
(local transfers-page (require :mode.transfers))

(local latest-transfers 0x8F570)
(local month-transfers 0x8EA00)
(local player-search 0x903C0)
(local choose-team 0x753A0)
(local count-managers 0x7A258)
(local no-manager 0x15EB0)          ; a page that says that nobody plays
(local teams-of-humans 8)
(local none -1)
;; The kinds of lists by month, as the original counts them from the first.
(local first-kind 3)
(local kinds [:british :italian :german :french :spanish :dutch :belgian :portuguese :other
              :released])

(fn to-signed [number]
  "The low 16 bits of a register as a number with its sign."
  (bit.arshift (bit.lshift number 16) 16))

(fn search [machine only-shortlist]
  "Show the search for players, or the shortlist, of a team that the player leads."
  (if (= 0 (to-signed (machine:call count-managers {:eax none :edx none :ebx 0})))
      (machine:call no-manager {})
      (do (set (. machine.memory.bytes layout.text) teams-of-humans)
          (let [team (to-signed (machine:call choose-team
                                              {:eax layout.text :edx none :ebx none}))]
            (when (<= 0 team)
              (machine:call player-search {:eax team :edx only-shortlist}))))))

(fn make-actions [machine]
  "What `mode/transfers.fnl` needs from the game."
  (let [{:memory guest} machine]
    {:read-game (fn [] (live-game.read guest))
     :read-transfers (fn [] (live-game.read-transfers guest))
     :keep-bug? machine.kept-bugs.wrong-transfer-year
     :open {:search (fn [] (search machine 0))
            :shortlist (fn [] (search machine 1))
            :latest (fn [] (machine:call latest-transfers {}))
            :months (fn [wanted]
                      (each [i kind (ipairs kinds)]
                        (when (= kind wanted)
                          (machine:call month-transfers {:eax (+ first-kind i -1)}))))}}))

(fn show-menu [machine]
  "The menu of transfers."
  (transfers-page.show-menu (make-actions machine) (page-display.make-display machine))
  0)

(fn show-latest [machine]
  "The latest transfers."
  (transfers-page.show-latest (make-actions machine) (page-display.make-display machine))
  0)

(fn show-months [machine {: eax}]
  "The transfers of the kind whose number is in `eax`, by month."
  (transfers-page.show-months (. kinds (+ 1 (- (% eax 0x100) first-kind))) (make-actions machine)
                              (page-display.make-display machine))
  0)

(fn show-team [machine {: eax}]
  "The transfers of the team whose number is in `eax`."
  (transfers-page.show-team (+ 1 (% eax 0x10000)) (make-actions machine)
                            (page-display.make-display machine))
  0)

{: show-menu : show-latest : show-months : show-team}
