;; memory.fnl -- Read and write the block of memory the original runs in.

(local ffi (require :ffi))
(local layout (require :host.layout))

(fn align [pointer]
  "The first properly aligned byte at or after `pointer`."
  (let [address (tonumber (ffi.cast :uintptr_t pointer))
        rest (% address layout.alignment)]
    (+ (ffi.cast "uint8_t*" pointer) (if (= rest 0) 0 (- layout.alignment rest)))))

(fn make-memory [?pointer]
  "Guest memory over the block at `?pointer`, or over a new one. `bytes` is indexed by address."
  (let [block (or ?pointer (ffi.new "uint8_t[?]" (+ layout.block-size layout.alignment)))]
    {: block :bytes (align block)}))

(fn read-u16 [memory address]
  "The unsigned 16-bit number at `address`."
  (. (ffi.cast "uint16_t*" (+ memory.bytes address)) 0))

(fn read-u32 [memory address]
  "The unsigned 32-bit number at `address`."
  (. (ffi.cast "uint32_t*" (+ memory.bytes address)) 0))

(fn read-i16 [memory address]
  "The signed 16-bit number at `address`."
  (. (ffi.cast "int16_t*" (+ memory.bytes address)) 0))

(fn write-u16 [memory address value]
  "Store the low 16 bits of `value` at `address`."
  (let [place (ffi.cast "uint16_t*" (+ memory.bytes address))]
    (set (. place 0) (bit.band value 0xFFFF))))

(fn write-u32 [memory address value]
  "Store the 32-bit `value` at `address`."
  (let [place (ffi.cast "uint32_t*" (+ memory.bytes address))]
    (set (. place 0) (% value 0x100000000))))

(fn read-string [memory address size]
  "The `size` bytes at `address`."
  (ffi.string (+ memory.bytes address) size))

(fn read-text [memory address]
  "The zero-terminated text at `address`."
  (ffi.string (+ memory.bytes address)))

(fn write-string [memory address text]
  "Copy the bytes of `text` to `address`."
  (ffi.copy (+ memory.bytes address) text (length text)))

{: make-memory
 : read-u16
 : read-u32
 : read-i16
 : write-u16
 : write-u32
 : read-string
 : read-text
 : write-string}
