;; page-display.fnl -- Show the port's own pages through the original, as long as it is there.
;;
;; The original's routines draw them. So its memory holds the same page as if it were its own, and
;; everything that builds on that goes on working: the pointer, the next page, the original's
;; pixels.

(local controls (require :host.controls))
(local font (require :io.font))
(local disk (require :host.disk))
(local layout (require :host.layout))
(local memory (require :host.memory))
(local text (require :io.text))

(local open-page 0x14D48)
(local pressed-button (+ layout.slide 0xF41E6))
(local current-picture (+ layout.slide 0x97F400))    ; the name of the photo behind the page
(local fill-box 0x18C7C)
(local filled-box 3)
(local draw-line 0xBD728)
(local surface-address (+ layout.slide 0xA47680))
(local draw-text 0x1A68C)
(local ask-control 0x13CE0)
(local color-address (+ layout.slide 0xADFE5C))
(local pen-x (+ layout.slide 0xADFE62))
(local pen-y (+ layout.slide 0xADFE64))
(local font-address (+ layout.slide 0xF41E4))
(local fill-mode (+ layout.slide 0xF41E2))
(local shading 4)
(local plain 3)
(local shade-color 64)
(local pictures {:pitch 0x16564})     ; the routine that draws each
(local nothing 0xFFFF)               ; what the routine returns if nothing was clicked
(local beside 0xFFFE)                ; and if something was dropped where no control is
(local show-part 0x17970)            ; copies it from the hidden page to the screen
(local keep-part 0x1AED4)             ; remembers it, up to its right and bottom edge
(local put-part-back 0x1AFD4)
(local opens-players (+ layout.slide 0xA3AF82))      ; whether a click on a player opens his page
(local stop-controls 0x13C7C)
(local restart-controls 0x13CAC)
(local clicked-half (+ layout.slide 0xA4497E))
(local left 1)
(local pressed-last (+ layout.slide 0xA4497C))       ; which button
(local right-button 2)

(fn fill [machine {: x : y : width : height} color]
  "Fill a rectangle in the current mode."
  (memory.write-u16 machine.memory color-address color)
  (machine:call fill-box {:eax filled-box :edx x :ebx y :ecx (+ x width -1)} (+ y height -1)))

(fn shade [machine step]
  "Dim a rectangle."
  (memory.write-u16 machine.memory fill-mode shading)
  (fill machine step shade-color)
  (memory.write-u16 machine.memory fill-mode plain))

(fn line [machine {: x : y : to-x : to-y : color}]
  "Draw a line; all of them are without gaps."
  (let [surface (memory.read-u32 machine.memory surface-address)]
    (machine:call draw-line {} surface x y to-x to-y color)))

(fn write [machine step]
  "Write a text."
  (let [{:memory guest} machine]
    (memory.write-string guest layout.text (.. (text.encode step.text) "\0"))
    (each [address value (pairs {color-address step.color pen-x step.x pen-y step.y
                                 font-address (- step.font 1)})]
      (memory.write-u16 guest address value))
    (machine:call draw-text {:eax layout.text})))

(fn show-picture [machine {: name : x : y}]
  "Draw one of the game's own pictures."
  (machine:call (. pictures name) {:eax x :edx y}))

(fn keep [machine {: number : x : y : width : height}]
  "Remember how a part of the page looks."
  (machine:call keep-part {:eax x :edx y :ebx (+ x width -1) :ecx (+ y height -1)} number))

(fn draw [machine step]
  "Carry out one step of a page."
  (case step.kind
    :fill (fill machine step step.color)
    :shade (shade machine step)
    :line (line machine step)
    :picture (show-picture machine step)
    :keep (keep machine step)
    :put-back (machine:call put-part-back {:eax step.number})
    :text (write machine step)))

(fn add [machine page]
  "Draw what is on `page`, and let its controls be clicked."
  (each [_ step (ipairs page.steps)] (draw machine step))
  (each [_ control (ipairs page.controls)] (controls.add-control machine.memory control)))

(fn show [machine page]
  "Draw a page, on the photo that is there already. A button that is still held from the page before
counts no more, or it would click here too."
  (machine:call open-page {:eax current-picture})
  (memory.write-u16 machine.memory pressed-button 0)
  (add machine page))

(fn change [machine page]
  "Draw some controls anew, and what is put back, on the page that is shown."
  (add machine page)
  (let [show-area (fn [{: x : y : width : height}]
                    (machine:call show-part {:eax x :edx y :ebx width :ecx height} 1))]
    (each [_ control (ipairs page.controls)] (show-area control))
    (each [_ step (ipairs page.steps)] (when (= step.kind :put-back) (show-area step)))))

(fn ask [machine ?useless]
  "Wait until a control is clicked, and return its number, but not for the useless one. For one that
is dragged the number comes as soon as it is picked up."
  (var number nothing)
  (while (or (= number nothing) (= number ?useless))
    (set number (bit.band (machine:call ask-control {}) 0xFFFF)))
  number)

(fn ask-target [machine {:stop ?stop :wake ?wake}]
  "Wait until the control that is dragged is dropped, and return the number of the one below it, or
nil for none. Meanwhile the controls from the first to the last in `:stop` do not count, and those
in `:wake` do."
  (let [switch (fn [routine ?range]
                 (when ?range
                   (let [[first last] ?range] (machine:call routine {:eax first :edx last}))))]
    (switch stop-controls ?stop)
    (switch restart-controls ?wake)
    (let [number (ask machine)]
      (switch restart-controls ?stop)
      (switch stop-controls ?wake)
      (when (not= number beside) number))))

(fn read-widths [machine number]
  "How wide each character of a font is, by its code."
  (let [path (disk.find-path machine.disk (.. "my" number ".fnt"))]
    (collect [code {: width} (pairs (. (font.read (disk.read-file path)) :characters))]
      (values code width))))

(fn measure [machine words number]
  "How wide a text is in a font."
  (when (not machine.letter-widths) (set machine.letter-widths {}))
  (when (not (. machine.letter-widths number))
    (set (. machine.letter-widths number) (read-widths machine number)))
  (let [widths (. machine.letter-widths number)]
    (accumulate [sum 0 character (: (text.encode words) :gmatch ".")]
      (+ sum (or (. widths (character:byte)) 0)))))

(fn make-display [machine]
  "What the modules in `ui/` need to show a page and to wait for the player."
  {:show (fn [page] (show machine page))
   :change (fn [page] (change machine page))
   :ask (fn [?useless] (ask machine ?useless))
   :ask-target (fn [ranges] (ask-target machine ranges))
   :draggable? (fn [number] (controls.draggable? machine.memory number))
   :open-players (fn [open?] (memory.write-u16 machine.memory opens-players (if open? 1 0)))
   :right-button? (fn [] (= right-button (. machine.memory.bytes pressed-last)))
   :on-left-half? (fn [] (= left (. machine.memory.bytes clicked-half)))
   :measure (fn [words number] (measure machine words number))})

{: make-display}
