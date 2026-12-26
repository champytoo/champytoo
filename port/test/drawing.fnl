;; drawing.fnl -- Draw again what the original says it draws, and compare every pixel.
;;
;;     luajit port/test/run.lua drawing

(local ffi (require :ffi))
(local canvas (require :test.canvas))
(local driver (require :test.driver))
(local states (require :test.states))
(local drawing (require :host.drawing))
(local machine (require :host.machine))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local video (require :host.video))

(local page (+ layout.slide 0xA47702))
(local write-text 0x1A68C)
(local pen-x 0xADFE62)
(local pen-y 0xADFE64)
(local font 0xF41E4)
(local narrowest 0xADFE52)
(local spare-room 0x2F00000)     ; far into the heap, where the original has nothing
(local main-menu "0 1 2 3 4 5 6")
(local go-on-control 0)
(local done-control 99)
(local first-shirt 64)           ; only there when a team has to be picked
(local pitch-page [79 83])       ; from the choice of a team
(local starts [:main :match-day])
(local steps 80)
(local expected-kinds [:fill :shade :line "line with gaps" :text "text with room" "keep page"
                       "keep screen" "put page" "put screen" "page pixels 303x429"])

(fn find-difference [pixels expected]
  "The first pixel that differs, as text, or nil."
  (faccumulate [?found nil place 0 (- video.picture-size 1) &until ?found]
    (when (not= (. pixels place) (. expected place))
      (string.format "%d,%d is %d, not %d" (% place video.width)
                     (math.floor (/ place video.width)) (. pixels place) (. expected place)))))

(fn compare [game copy where]
  "Raise unless the page and the screen are the same as the original's."
  (let [screen (ffi.new "uint8_t[?]" video.picture-size)]
    (video.copy-picture game.memory screen)
    (each [surface expected (pairs {:page (+ game.memory.bytes page) : screen})]
      (when (not= 0 (ffi.C.memcmp (. copy surface) expected video.picture-size))
        (error (.. where ": " surface " " (find-difference (. copy surface) expected)) 0)))))

(fn follow [state]
  "A machine in `state`, and a copy of what it draws."
  (let [copy (canvas.make-canvas)
        game (states.restore state {:draw (fn [command] (canvas.apply copy command))})]
    (drawing.draw-all game)
    (values game copy)))

(fn press [game copy number]
  "Press a control and compare."
  (driver.press game number)
  (compare game copy (.. "after control " number)))

(fn write-spaced []
  "Call the routine for text as the page of team form does, which gives each letter the same room.
At the start of a season that page is still empty."
  (let [(game copy) (follow :main)
        guest game.memory
        text (+ layout.heap spare-room)]
    (memory.write-string guest text "WDLil\0")
    (each [address value (pairs {pen-x 100 pen-y 200 font 3 narrowest 11})]
      (memory.write-u16 guest (+ layout.slide address) value))
    (machine.call game write-text {:eax text})
    (compare game copy "spaced text")
    copy.counts))

(fn open-pitch []
  "The one page with a picture that does not fill the screen."
  (let [(game copy) (follow :match-day)]
    (each [_ number (ipairs pitch-page)] (press game copy number))
    copy.counts))

(fn list-safe [game]
  "The numbers of the controls that do not let days go by."
  (let [numbers (driver.list-numbers game)
        ?slow (if (= main-menu (table.concat numbers " ")) go-on-control
                  (states.has-control? game first-shirt) done-control)]
    (icollect [_ number (ipairs numbers)] (when (not= number ?slow) number))))

(fn wander [state]
  "Press all kinds of controls, one after another."
  (let [(game copy) (follow state)]
    (for [step 1 steps]
      (let [numbers (list-safe game)]
        (press game copy (. numbers (+ 1 (% (* step step 7) (length numbers)))))))
    copy.counts))

(fn run []
  "Go through it all, and make sure that each kind of drawing was among it."
  (let [all [(write-spaced) (open-pitch)]]
    (each [_ state (ipairs starts)] (table.insert all (wander state)))
    (each [_ kind (ipairs expected-kinds)]
      (assert (accumulate [found? false _ counts (ipairs all)] (or found? (. counts kind)))
              (.. "nothing tried: " kind)))))

{: run}
