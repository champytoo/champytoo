;; machine.fnl -- The original running: its program in a processor, with DOS done in Fennel.

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local layout (require :host.layout))
(local executable (require :host.executable))
(local clock (require :host.clock))
(local disk (require :host.disk))
(local dos (require :host.dos))
(local extender (require :host.extender))
(local video (require :host.video))
(local input (require :host.input))
(local printer (require :host.printer))
(local shortcuts (require :host.shortcuts))
(local stack-checks (require :host.stack-checks))
(local text-field (require :host.text-field))
(local controls (require :host.controls))
(local current-game (require :host.current-game))
(local drawing (require :host.drawing))
(local fixes (require :host.fixes))
(local own-pages (require :host.own-pages))

(local page 0x1000)
(local program-name "cm2e16.exe")
(local program-version "2.93")
(local start-flags 0x202)
;; Where the program waits for the mouse handler to change the button, without asking DOS for
;; anything: a loop at the end of dragging, and the routine that every other such loop calls.
(local button-waits [0x17E81 0x1367C])
(local interrupts {0x10 video.serve 0x16 input.serve-keyboard 0x17 printer.serve 0x21 dos.serve
                   0x31 extender.serve 0x33 input.serve-mouse 0xF0 input.finish-mouse})

(fn halt [machine reason ?message]
  "Stop running after this instruction. `reason` is `:asked`, `:exit` or `:failed`."
  (when (not machine.ending) (set machine.ending {: reason :message ?message}))
  (unicorn.stop machine.cpu))

(fn get-place [machine]
  "The listing address the program is at, for messages."
  (string.format "%x" (- (unicorn.get machine.cpu :eip) layout.slide)))

(fn fail [machine message]
  "Stop because something went wrong."
  (halt machine :failed (.. message " at " (get-place machine))))

(fn exit [machine code]
  "The program is done."
  (halt machine :exit (tostring code)))

(fn miss [machine request]
  "Count a request that nothing answers; the program goes on."
  (when (not (. machine.missed request)) (machine:log :missed request (get-place machine)))
  (set (. machine.missed request) (+ 1 (or (. machine.missed request) 0))))

(fn guard [machine action]
  "`action` as a hook: an error in it may not cross into the C code around it, so it stops the run."
  (fn [engine ...]
    (let [(ok? result) (xpcall action debug.traceback ...)]
      (when (not ok?) (halt machine :failed result))
      (if ok? result 0))))

(fn put-descriptor [guest index base limit access]
  "Describe a segment in the processor's own packed form."
  (let [at (+ layout.gdt (* 8 index))
        large? (> limit 0xFFFFF)
        size (if large? (math.floor (/ limit page)) limit)
        flags (if large? 0xC0 0x40)]
    (memory.write-u16 guest at size)
    (memory.write-u16 guest (+ at 2) base)
    (memory.write-u16 guest (+ at 4) (+ (% (math.floor (/ base 0x10000)) 0x100) (* 0x100 access)))
    (memory.write-u16 guest (+ at 6) (+ flags (math.floor (/ size 0x10000))
                                        (* 0x100 (math.floor (/ base 0x1000000)))))))

(fn prepare-segments [{: cpu :memory guest}]
  "Give the program the flat segments DOS/4GW gives it."
  (put-descriptor guest 1 0 0xFFFFFFFF 0x9B)
  (put-descriptor guest 2 0 0xFFFFFFFF 0x93)
  (put-descriptor guest 3 layout.psp 0xFFFF 0x93)
  (put-descriptor guest 4 layout.environment 0xFFFF 0x93)
  (unicorn.put-descriptors cpu layout.gdt 40)
  (unicorn.put cpu :cs layout.code-selector)
  (each [_ name (ipairs [:ds :ss :fs :gs])] (unicorn.put cpu name layout.data-selector))
  (unicorn.put cpu :es layout.psp-selector))

(fn prepare-program [{: cpu :memory guest : program} arguments]
  "Lay out what DOS leaves in memory for a starting program."
  (memory.write-u16 guest (+ layout.psp 0x2C) layout.environment-selector)
  (memory.write-string guest (+ layout.psp 0x80)
                       (.. (string.char (+ 1 (length arguments))) " " arguments "\r"))
  (memory.write-string guest layout.environment "PATH=C:\\\0\0\1\0C:\\CM2.EXE\0")
  (memory.write-string guest layout.returned "\xCC")
  (memory.write-string guest layout.mouse-returned "\xCD\xF0")
  (unicorn.put cpu :esp program.stack)
  (unicorn.put cpu :eflags start-flags))

(fn map-memory [{: cpu :memory guest : program}]
  "Show the program the three parts of memory it may use; anything else is a mistake."
  (let [end (* page (+ 1 (math.ceil (/ program.top page))))]
    (each [_ [start size] (ipairs [[0 layout.low-size]
                                   [program.base (- end program.base)]
                                   [layout.heap (- layout.memory-size layout.heap)]])]
      (unicorn.map cpu start size (+ guest.bytes start))))
  (unicorn.expect-code cpu [[0 page] [program.base program.code-end]]))

(fn serve-interrupt [machine number]
  "Answer one of the program's interrupts."
  (let [?serve (. interrupts number)]
    (if ?serve (?serve machine) (fail machine (string.format "interrupt %02x" number)))))

(fn run-from [machine address]
  "Run from `address` until something ends it; returns why, as `{:reason :message}`."
  (set machine.ending nil)
  (let [?message (unicorn.run machine.cpu address layout.returned)]
    (or machine.ending
        (if ?message {:reason :failed :message (.. ?message " at " (get-place machine))}
            {:reason :returned}))))

(fn pause [machine ending]
  "Tell whoever called `boot`, `start` or `resume` why the program stopped; returns when it is to go
on. Outside of those nobody can let it go on, so that is an error."
  (if (= (coroutine.running) machine.thread) (coroutine.yield ending)
      (error (or ending.message ending.reason))))

(fn stand-in [machine {: action : registers}]
  "Do in Fennel what a routine of the original does that was about to begin, and return from it."
  (let [{: cpu :memory guest} machine
        outermost? (= nil machine.replaced-at)]
    (when outermost?
      (set machine.replaced-at {: registers :page-counts (controls.read-page-counts guest)}))
    (let [result (action machine registers)]
      (each [name value (pairs registers)] (unicorn.put cpu name value))
      (unicorn.put cpu :eax result)
      (unicorn.put cpu :eip (memory.read-u32 guest registers.esp))
      (unicorn.put cpu :esp (+ registers.esp 4)))
    (when outermost? (set machine.replaced-at nil))))

(fn run-until-returned [machine address]
  "Run from `address` until the routine that it is in has returned."
  (var ?next address)
  (while ?next
    (let [ending (run-from machine ?next)]
      (case ending.reason
        :returned (set ?next nil)
        :replaced (do (stand-in machine ending)
                      (set ?next (unicorn.get machine.cpu :eip)))
        _ (do (pause machine ending)
              (set ?next (unicorn.get machine.cpu :eip)))))))

(fn go-on [machine]
  "Let the program's thread run until it pauses or ends; returns why it did."
  (let [{: thread} machine
        (ok? ending) (coroutine.resume thread)]
    (when (or (not ok?) (= nil ending)) (set machine.thread nil))
    (if ok? (or ending {:reason :returned})
        {:reason :failed :message (debug.traceback thread (tostring ending))})))

(fn start [machine action]
  "Begin with `action`, a function that may `call` the original's routines."
  (set machine.thread (coroutine.create action))
  (go-on machine))

(fn boot [machine]
  "Run the program from its start."
  (start machine (fn [] (run-until-returned machine machine.program.entry))))

(fn resume [machine]
  "Go on after `halt`, or after a snapshot was restored."
  (if machine.thread (go-on machine)
      (start machine (fn []
                       (run-until-returned machine (unicorn.get machine.cpu :eip))))))

(fn call [machine listing registers ...]
  "Call one of the original's routines, by listing address, with `registers` and stack arguments;
returns its `eax` as a signed number."
  (let [{: cpu :memory guest} machine
        saved (unicorn.get cpu :esp)            ; the original checks that it stays on its own stack
        stack (- saved (* 4 (+ 1 (select "#" ...))))]
    (memory.write-u32 guest stack layout.returned)
    (each [i value (ipairs [...])] (memory.write-u32 guest (+ stack (* 4 i)) value))
    (unicorn.put cpu :esp stack)
    (each [name value (pairs registers)] (unicorn.put cpu name value))
    (run-until-returned machine (+ listing layout.slide))
    (unicorn.put cpu :esp saved)
    (bit.tobit (unicorn.get cpu :eax))))

(fn replace-routine [machine action]
  "At the start of a routine: let `action` do its work. It gets the machine and the registers, and
returns the result."
  (let [registers (collect [_ name (ipairs unicorn.general)]
                    (values name (unicorn.get machine.cpu name)))]
    (set machine.ending {:reason :replaced : action : registers})
    (unicorn.stop machine.cpu)))

(fn add-hooks [machine {: slow? : original-pages? : bugs :draw ?draw}]
  "Connect the processor to the services, and to what the options of `make-machine` ask for."
  (let [add (fn [name action ?begin ?end]
              (unicorn.add-hook machine.cpu name (guard machine action) ?begin ?end))]
    (add :interrupt (fn [number] (serve-interrupt machine number)))
    (add :port-out (fn [port size value] (video.write-port machine port size value)))
    (add :port-in (fn [port] (video.read-port machine port)))
    (fn add-at [listing action]
      "Call `action` each time the program gets to a listing address."
      (add :code action (+ listing layout.slide) (+ listing layout.slide)))
    (each [_ wait (ipairs button-waits)]
      (add-at wait (fn [] (input.poll machine) (input.deliver-mouse machine))))
    (add-at current-game.saving-done (fn [] (set machine.saved? true)))
    (add-at text-field.asks-at (fn [] (text-field.note-asking machine)))
    (fixes.install machine (or bugs {}) add-at)
    (when ?draw (drawing.install machine ?draw add-at))
    (when (not slow?) (shortcuts.install machine add-at))
    (when (not original-pages?)
      (each [address action (pairs own-pages.routines)]
        (add-at address (fn [] (replace-routine machine action)))))))

(fn check-version [program]
  "The same program, if it is the version that every address here belongs to."
  (assert (program:find program-version 1 true)
          (.. program-name " is another version; install the official patch, v" program-version))
  program)

(fn make-machine [options]
  "The original, ready to boot. `options`: `library`, the path of the Unicorn library; `game-folder`
and `written-folder`; and if wanted `block`, memory to run in; `start` and `get-seconds`, the clock;
`arguments`, the command line; `log`, called with each notable event; `slow?`, to run every loop of
the original itself; `original-pages?`, to leave it the pages that the port has too; `bugs`, names
from `fixes.fnl` to leave unfixed; `while-alone`, which calls a function while no other thread looks
at the picture; `draw`, called with each command of `drawing.fnl`."
  (let [guest (memory.make-memory options.block)
        game-disk (disk.make-disk options.game-folder options.written-folder)
        path (assert (disk.find-path game-disk program-name)
                     (.. "there is no CM2E16.EXE in " options.game-folder))
        program (disk.read-file path)
        machine {:cpu (unicorn.open options.library)
                 :memory guest
                 :program (executable.load (check-version program) guest layout.slide)
                 :disk game-disk
                 :files (dos.make-files)
                 :clock (clock.make-clock (or options.start 883656000) options.get-seconds)
                 :input (input.make-input)
                 :video (video.make-video)
                 :heap-top layout.heap
                 :dos-top layout.dos-memory
                 :missed {}
                 :kept-bugs (or options.bugs {})
                 :while-alone (or options.while-alone (fn [action] (action)))
                 :log (if options.log (fn [_ ...] (options.log ...)) (fn []))
                 : fail : exit : miss : call}]
    (stack-checks.remove guest machine.program)
    (map-memory machine)
    (prepare-segments machine)
    (prepare-program machine (or options.arguments ""))
    (add-hooks machine options)
    machine))

(fn close [machine]
  "Give back the memory of a machine that is not used any more."
  (unicorn.close machine.cpu)
  (set machine.memory nil))

{: make-machine : close : halt : start : boot : resume : call}
