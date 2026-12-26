;; host.fnl -- The original has to boot, open New Game and draw the right pictures.
;;
;;     luajit port/test/run.lua host
;;
;; The checksums are of pictures the first, Python version of this host drew. With the clock that
;; moves only when looked at, a run is the same every time, random backgrounds included.

(local ffi (require :ffi))
(local driver (require :test.driver))
(local setup (require :test.setup))
(local video (require :host.video))
(local snapshot (require :host.snapshot))

(local prime 65599)
(local steps [{:name :front :controls "0 4 5 6 7 99" :checksum 711094185}
              {:name :leagues :press 0 :controls "0 1 2 3 4 5 6 7 8 99" :checksum 3195780661}
              {:name :chosen :press 0 :controls "0 1 2 3 4 5 6 7 8 99" :checksum 462954420}
              {:name :slots :press 99 :controls "1 2 3 4 5 6 7 99" :checksum 639434631}])

(fn sum-picture [guest]
  "A number that changes when any pixel of the picture does."
  (let [size (* video.width video.height)
        pixels (ffi.new "uint8_t[?]" size)]
    (video.copy-picture guest pixels)
    (faccumulate [sum 0 i 0 (- size 1)]
      (% (+ (* sum prime) (. pixels i)) 0x100000000))))

(fn expect [step what found expected]
  "Raise unless a step gave what it should."
  (when (not= found expected)
    (error (string.format "%s: %s is %s, not %s" step.name what found expected) 0)))

(fn check-snapshot [game]
  "A new machine that goes on from a snapshot has to do what this one does."
  (let [path (.. (setup.make-folder) "/slots")
        other (driver.attach (setup.make-game))]
    (snapshot.save game path)
    (snapshot.restore other path)
    (each [_ each-game (ipairs [game other])] (driver.press each-game 99))
    (expect {:name :snapshot} :picture (sum-picture other.memory) (sum-picture game.memory))
    (expect {:name :snapshot} :controls (table.concat (driver.list-numbers other) " ")
            (table.concat (driver.list-numbers game) " "))))

(fn run []
  "Go through the steps."
  (let [game (driver.attach (setup.make-game))]
    (each [_ step (ipairs steps)]
      (if step.press (driver.press game step.press) (driver.start game))
      (expect step :controls (table.concat (driver.list-numbers game) " ") step.controls)
      (expect step :picture (sum-picture game.memory) step.checksum))
    (check-snapshot game)))

{: run}
