;; tactics-bridge.fnl -- Let the port's page of a team's tactics stand in for the original's.

(local layout (require :host.layout))
(local live-game (require :host.live-game))
(local live-match (require :host.live-match))
(local memory (require :host.memory))
(local messages (require :host.messages))
(local page-display (require :host.page-display))
(local squad-rules (require :host.squad-rules))
(local tactics-page (require :mode.tactics))

(local rules-page 0x43A68)          ; how a round of a competition is decided
(local clubs {:start (+ layout.slide 0x585260) :size 0x5BA})
(local lineup-part {:offset 0x125 :size 0x52})        ; of a club: from the shirts to set pieces

(fn keep [{:memory guest} team]
  "Remember the lineup of a team and the match. Returns a function that brings both back."
  (let [restore-match (live-match.keep guest)
        at (+ clubs.start (* clubs.size (- team 1)) lineup-part.offset)
        kept (memory.read-string guest at lineup-part.size)]
    (fn []
      (restore-match)
      (memory.write-string guest at kept))))

(fn make-actions [machine]
  "What `mode/tactics.fnl` needs from the game."
  (let [{:memory guest} machine
        read-game (fn [] (live-game.read guest))]
    {: read-game
     :read-match (fn [] (live-match.read guest))
     :keep (fn [team] (keep machine team))
     :store-club (fn [team club] (live-game.write guest :clubs team club))
     :store-match (fn [changed] (live-match.write guest changed))
     :answers (squad-rules.make-rules machine (. (read-game) :today))
     :open {:message (fn [team title words] (messages.show machine team title words))
            :question (fn [team title words] (messages.ask machine team title words))
            :rules (fn [competition round]
                     (machine:call rules-page {:eax (- competition 1) :edx round}))}}))

(fn show [machine {: eax : ebx : edx}]
  "The page of the team whose number is in `eax`; `edx` is 1 for the away side, and `ebx` is not 0
before a shootout."
  (tactics-page.run {:team (+ 1 (% eax 0x10000))
                     :side (if (= 0 (% edx 0x100)) :home :away)
                     :shootout? (not= 0 (% ebx 0x100))}
                    (make-actions machine) (page-display.make-display machine))
  0)

{: show}
