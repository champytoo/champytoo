;; dos.fnl -- The DOS services the program asks for with interrupt 21h.
;;
;; Every service gets the machine and the four general registers, and answers in the registers.

(local unicorn (require :host.unicorn))
(local memory (require :host.memory))
(local clock (require :host.clock))
(local disk (require :host.disk))
(local extender (require :host.extender))
(local input (require :host.input))

(local carry 1)
(local not-found 2)
(local bad-handle 6)
(local out-of-memory 8)
(local no-more-files 18)
(local first-handle 5)
(local plain-file 0)
(local screen-device 0x80D3)

(fn make-files []
  "No open files yet."
  {:open {}})

(fn find-free-handle [files]
  "The lowest handle that no open file has. The program's C library only knows small ones, and loses
long writes to any other without a word."
  (var handle first-handle)
  (while (. files.open handle) (set handle (+ handle 1)))
  handle)

(fn fail [machine code]
  "Tell the program that its request failed, and why."
  (unicorn.put-flag machine.cpu carry true)
  (unicorn.put-low machine.cpu :eax code))

(fn get-file [machine ebx]
  "The open file whose handle is in `ebx`, or nil."
  (. machine.files.open (% ebx 0x10000)))

(fn turn-to [entry direction]
  "C files need a seek between reading and writing."
  (when (not= entry.direction direction)
    (entry.file:seek :cur 0)
    (set entry.direction direction)))

(fn open-as [machine edx mode]
  "Open the file named at `edx` and answer with its handle."
  (let [name (memory.read-text machine.memory edx)
        ?entry (disk.open-file machine.disk name mode)
        handle (find-free-handle machine.files)]
    (machine:log mode name (if ?entry "" :missing))
    (if ?entry
        (do (set (. machine.files.open handle) ?entry)
            (unicorn.put machine.cpu :eax handle))
        (fail machine not-found))))

(fn create-file [machine eax ebx ecx edx]
  "3Ch: make an empty file."
  (open-as machine edx :create))

(fn open-file [machine eax ebx ecx edx]
  "3Dh: open a file to read it, or to change it."
  (open-as machine edx (if (= 0 (% eax 4)) :read :change)))

(fn close-file [machine eax ebx]
  "3Eh: close a file."
  (let [?entry (get-file machine ebx)]
    (when ?entry
      (?entry.file:close)
      (set (. machine.files.open (% ebx 0x10000)) nil))))

(fn read-file [machine eax ebx ecx edx]
  "3Fh: read `ecx` bytes to `edx`."
  (let [?entry (get-file machine ebx)]
    (when ?entry (turn-to ?entry :reading))
    (let [data (or (and ?entry (?entry.file:read ecx)) "")]
      (memory.write-string machine.memory edx data)
      (unicorn.put machine.cpu :eax (length data)))))

(fn write-file [machine eax ebx ecx edx]
  "40h: write `ecx` bytes from `edx`; none at all means that the file ends here. What goes to the
console goes to the log."
  (let [?entry (get-file machine ebx)
        data (memory.read-string machine.memory edx ecx)]
    (if (or (not ?entry) ?entry.console?) (machine:log :console data)
        (= ecx 0) (disk.cut-file ?entry)
        (do (turn-to ?entry :writing)
            (?entry.file:write data)))
    (unicorn.put machine.cpu :eax ecx)))

(fn move-in-file [machine eax ebx ecx edx]
  "42h: move to a place in a file, counted from its start, from here or from its end."
  (let [?entry (get-file machine ebx)
        distance (+ (* (% ecx 0x10000) 0x10000) (% edx 0x10000))
        signed (if (>= distance 0x80000000) (- distance 0x100000000) distance)]
    (if ?entry
        (let [position (case (% eax 0x100)
                         0 (?entry.file:seek :set distance)
                         1 (?entry.file:seek :cur signed)
                         2 (?entry.file:seek :end signed))]
          (unicorn.put-low machine.cpu :eax position)
          (unicorn.put-low machine.cpu :edx (math.floor (/ position 0x10000))))
        (fail machine bad-handle))))

(fn delete-file [machine eax ebx ecx edx]
  "41h: delete a file."
  (let [name (memory.read-text machine.memory edx)]
    (machine:log :delete name)
    (when (not (disk.delete-file machine.disk name)) (fail machine not-found))))

(fn read-attributes [machine eax ebx ecx edx]
  "43h: does the file exist, and is it an ordinary one?"
  (if (disk.find-path machine.disk (memory.read-text machine.memory edx))
      (unicorn.put-low machine.cpu :ecx 0x20)
      (fail machine not-found)))

(fn describe-handle [machine eax ebx]
  "44h: is this handle a file or the screen?"
  (unicorn.put-low machine.cpu :edx (if (get-file machine ebx) plain-file screen-device)))

(fn find-first [machine eax ebx ecx edx]
  "4Eh: look for a file by its exact name."
  (let [name (memory.read-text machine.memory edx)
        ?path (disk.find-path machine.disk name)]
    (if ?path
        (let [at (+ machine.files.search-result 0x15)
              data (disk.read-file ?path)]
          (memory.write-string machine.memory at "\x20\0\0\x21\x2A")
          (memory.write-u32 machine.memory (+ at 5) (length data))
          (memory.write-string machine.memory (+ at 9)
                               (.. (string.sub (string.upper (disk.get-name name)) 1 12) "\0")))
        (fail machine no-more-files))))

(fn find-next [machine]
  "4Fh: there is never a second file of the same name."
  (fail machine no-more-files))

(fn place-search-result [machine eax ebx ecx edx]
  "1Ah: where `find-first` puts what it finds."
  (set machine.files.search-result edx))

(fn read-date [machine]
  "2Ah: the date."
  (let [date (clock.read-date machine.clock)]
    (unicorn.put-low machine.cpu :ecx date.year)
    (unicorn.put-low machine.cpu :edx (+ (* date.month 0x100) date.day))
    (unicorn.put-low machine.cpu :eax (- date.wday 1))))

(fn read-time [machine]
  "2Ch: the time of day."
  (clock.look machine.clock machine.memory)
  (when machine.on-look (machine:on-look))
  (let [date (clock.read-date machine.clock)]
    (unicorn.put-low machine.cpu :ecx (+ (* date.hour 0x100) date.min))
    (unicorn.put-low machine.cpu :edx (+ (* date.sec 0x100) date.hundredths))))

(fn read-free-space [machine]
  "36h: plenty of room on the disk."
  (unicorn.put-low machine.cpu :eax 64)
  (unicorn.put-low machine.cpu :ebx 0x7FFF)
  (unicorn.put-low machine.cpu :ecx 512)
  (unicorn.put-low machine.cpu :edx 0xFFFF))

(fn read-drive [machine]
  "19h: the program is on drive C."
  (unicorn.put-low machine.cpu :eax 2))

(fn read-folder [machine]
  "47h: the program is in the drive's top folder."
  (memory.write-string machine.memory (unicorn.get machine.cpu :esi) "\0"))

(fn read-version [machine]
  "30h: DOS 7."
  (unicorn.put machine.cpu :eax 7))

(fn find-extender [machine]
  "FFh: DOS/4GW is here."
  (unicorn.put machine.cpu :eax 0x4734FFFF))

(fn allocate [machine eax ebx]
  "48h: hand out `ebx` paragraphs of memory."
  (let [?address (extender.allocate machine (* ebx 16))]
    (if ?address (unicorn.put machine.cpu :eax ?address) (fail machine out-of-memory))))

(fn check-key [machine eax]
  "0Bh: is a key waiting?"
  (input.poll machine)
  (unicorn.put-low machine.cpu :eax
                   (+ (- eax (% eax 0x100)) (if (input.key-waiting? machine.input) 0xFF 0)))
  (input.deliver-mouse machine))

(fn read-key [machine eax]
  "07h and 08h: take a key."
  (let [?code (input.take-character machine.input)]
    (if ?code
        (unicorn.put-low machine.cpu :eax (+ (- eax (% eax 0x100)) ?code))
        (machine:fail "the program waits for a key that nobody can press"))))

(fn read-vector [machine]
  "35h: no interrupt has a handler worth keeping."
  (unicorn.put machine.cpu :ebx 0))

(fn accept []
  "A request that needs no action here."
  nil)

(local services
  {0x07 read-key 0x08 read-key 0x0B check-key 0x0E accept 0x19 read-drive 0x1A place-search-result
   0x25 accept 0x2A read-date 0x2C read-time 0x30 read-version 0x35 read-vector 0x36 read-free-space
   0x3B accept 0x3C create-file 0x3D open-file 0x3E close-file 0x3F read-file 0x40 write-file
   0x41 delete-file 0x42 move-in-file 0x43 read-attributes 0x44 describe-handle 0x47 read-folder
   0x48 allocate 0x49 accept 0x4A accept 0x4E find-first 0x4F find-next 0x57 accept 0x58 accept
   0xFF find-extender})

(fn serve [machine]
  "Answer interrupt 21h."
  (let [{: cpu} machine
        eax (unicorn.get cpu :eax)
        number (math.floor (/ (% eax 0x10000) 0x100))
        ?service (. services number)]
    (unicorn.put-flag cpu carry false)
    (if ?service
        (?service machine (% eax 0x10000) (unicorn.get cpu :ebx) (unicorn.get cpu :ecx)
                  (unicorn.get cpu :edx))
        (= number 0x4C) (machine:exit (% eax 0x100))
        (machine:miss (string.format "DOS service %04x" (% eax 0x10000))))))

{: make-files : serve}
