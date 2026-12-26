;; snapshot.fnl -- Save a stopped machine to a file, and go on from it later in a new one.
;;
;; A snapshot is a Fennel table on the first line, and after it the bytes that the table's `:parts`
;; and `:written` count, in that order. It holds the original's memory: never commit one.

(local ffi (require :ffi))
(local fennel (require :lib.fennel))
(local unicorn (require :host.unicorn))
(local clock (require :host.clock))
(local disk (require :host.disk))
(local layout (require :host.layout))
(local stack-checks (require :host.stack-checks))

(local processor-state [:eax :ebx :ecx :edx :esi :edi :ebp :esp :eip :eflags
                        :ds :es :fs :gs :fpcw :fpsw :fptag])

(fn list-parts [machine]
  "The stretches of memory that are in use, as `[address size]`."
  [[0 layout.low-size]
   [machine.program.base (- machine.program.top machine.program.base)]
   [layout.heap (- machine.heap-top layout.heap)]
   [layout.video (- layout.block-size layout.video)]])

(fn describe-files [files]
  "The open files, by handle: what to open again, and where to go on."
  (collect [handle {: file : name : mode} (pairs files.open)]
    (values handle {: name :mode (if (= mode :read) :read :change) :position (file:seek)})))

(fn read-written [folder]
  "What the original has written so far: `[name contents]` for each file, by name."
  (let [names (icollect [_ name (pairs (disk.list-names folder))] name)]
    (table.sort names)
    (icollect [_ name (ipairs names)] [name (disk.read-file (.. folder "/" name))])))

(fn save [machine path]
  "Save `machine`, stopped where it asks for input, to the file at `path`."
  (let [parts (list-parts machine)
        written (read-written machine.disk.written-folder)
        {: keys : mouse : events : polls : handler : interrupted} machine.input
        header {:processor (collect [_ name (ipairs processor-state)]
                             (values name (unicorn.get machine.cpu name)))
                : parts
                :written (icollect [_ [name data] (ipairs written)] [name (length data)])
                :open-files (describe-files machine.files)
                :search-result machine.files.search-result
                :input {: keys : mouse : events : polls : handler : interrupted}
                :video machine.video
                :start machine.clock.start
                :milliseconds machine.clock.milliseconds
                :heap-top machine.heap-top
                :dos-top machine.dos-top}
        file (assert (io.open path :wb))]
    (file:write (fennel.view header {:one-line? true}) "\n")
    (each [_ [address size] (ipairs parts)]
      (file:write (ffi.string (+ machine.memory.bytes address) size)))
    (each [_ [_ data] (ipairs written)] (file:write data))
    (assert (file:close))))

(fn open-files [machine descriptions]
  "Open the files that were open, each at its old place."
  (collect [handle {: name : mode : position} (pairs descriptions)]
    (let [entry (assert (disk.open-file machine.disk name mode) (.. name " is gone"))]
      (entry.file:seek :set position)
      (values handle entry))))

(fn restore [machine path]
  "Make a new machine continue from the file at `path`. Its folder for writing has to be empty."
  (let [file (assert (io.open path :rb))
        header (fennel.eval (file:read "*l"))]
    (each [_ [address size] (ipairs header.parts)]
      (ffi.copy (+ machine.memory.bytes address) (file:read size) size))
    (stack-checks.remove machine.memory machine.program)      ; old snapshots still have them
    (each [_ [name size] (ipairs header.written)]
      (disk.write-file (.. machine.disk.written-folder "/" name)
                       (if (= size 0) "" (file:read size))))
    (file:close)
    (each [name value (pairs header.processor)] (unicorn.put machine.cpu name value))
    (each [name value (pairs header.input)] (set (. machine.input name) value))
    (set machine.video header.video)
    (set machine.files.open (open-files machine header.open-files))
    (set machine.files.search-result header.search-result)
    (set machine.clock.start header.start)
    (clock.resume-at machine.clock header.milliseconds)
    (set machine.heap-top header.heap-top)
    (set machine.dos-top header.dos-top)))

{: save : restore}
