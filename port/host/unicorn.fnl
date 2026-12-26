;; unicorn.fnl -- An x86 processor: the Unicorn emulator library through LuaJIT's FFI.

(local ffi (require :ffi))

(ffi.cdef "
typedef struct uc_struct uc_engine;
typedef size_t uc_hook;
typedef struct { uint16_t selector; uint64_t base; uint32_t limit; uint32_t flags; } uc_x86_mmr;
typedef struct { uint64_t address; int rights; } page_entry;
int uc_open(int arch, int mode, uc_engine **engine);
int uc_close(uc_engine *engine);
const char *uc_strerror(int code);
int uc_mem_map_ptr(uc_engine *engine, uint64_t address, uint64_t size, uint32_t rights, void *at);
int uc_reg_read(uc_engine *engine, int number, void *value);
int uc_reg_write(uc_engine *engine, int number, const void *value);
int uc_emu_start(uc_engine *engine, uint64_t begin, uint64_t end, uint64_t timeout, size_t count);
int uc_emu_stop(uc_engine *engine);
int uc_ctl(uc_engine *engine, uint32_t control, ...);
int uc_hook_add(uc_engine *engine, uc_hook *hook, int kind, void *callback, void *data,
                uint64_t begin, uint64_t end, ...);
int uc_hook_del(uc_engine *engine, uc_hook hook);
")

(local x86 4)
(local protected-mode 4)
(local all-rights 7)
(local data-rights 3)               ; read and write, but not run
(local use-own-pages 0x4400000C)    ; the control that lets the `page` hook decide what a page is
(local numbers {:eax 19 :ebx 21 :ecx 22 :edx 24 :esi 29 :edi 23 :ebp 20 :esp 30 :eip 26 :eflags 25
                :cs 11 :ds 17 :es 28 :fs 32 :gs 33 :ss 49 :fpcw 246 :fpsw 31 :fptag 247})
(local gdtr 243)
(local general [:eax :ebx :ecx :edx :esi :edi :ebp :esp :eip :eflags])

;; What each kind of hook watches, and the C function it calls. A hook for access to missing memory
;; would make every write six times slower; `run` reports such access anyway.
(local hooks {:interrupt {:kind 1 :type "void(*)(uc_engine*, uint32_t, void*)"}
              :code {:kind 4 :type "void(*)(uc_engine*, uint64_t, uint32_t, void*)"}
              :page {:kind 0x20000
                     :type "bool(*)(uc_engine*, uint64_t, int, page_entry*, void*)"}
              :port-in {:kind 2 :type "uint32_t(*)(uc_engine*, uint32_t, int, void*)"
                        :instruction 218}
              :port-out {:kind 2 :type "void(*)(uc_engine*, uint32_t, int, uint32_t, void*)"
                         :instruction 500}})

(fn check [cpu code]
  "Raise the library's own message unless `code` says all went well."
  (when (not= code 0)
    (error (.. "Unicorn: " (ffi.string (cpu.library.uc_strerror code))) 2)))

(fn open [library-path]
  "A 32-bit x86 processor with no memory yet, from the library at `library-path`."
  (let [library (ffi.load library-path)
        engine (ffi.new "uc_engine*[1]")
        cpu {: library :value (ffi.new "uint64_t[2]") :callbacks {}}]
    (check cpu (library.uc_open x86 protected-mode engine))
    (set cpu.engine (. engine 0))
    cpu))

(fn map [cpu address size pointer]
  "Let the program use `size` bytes at `address`; they live at `pointer`."
  (check cpu (cpu.library.uc_mem_map_ptr cpu.engine address size all-rights pointer)))

(fn get [cpu name]
  "The value of the register called `name`."
  (set (. cpu.value 0) 0)
  (cpu.library.uc_reg_read cpu.engine (. numbers name) cpu.value)
  (tonumber (. cpu.value 0)))

(fn put [cpu name value]
  "Give the register called `name` a value, wrapped to 32 bits."
  (set (. cpu.value 0) (% value 0x100000000))
  (cpu.library.uc_reg_write cpu.engine (. numbers name) cpu.value))

(fn put-low [cpu name value]
  "Give the lower half of the register called `name` a value; the upper half stays."
  (let [old (get cpu name)]
    (put cpu name (+ (- old (% old 0x10000)) (% value 0x10000)))))

(fn put-flag [cpu flag on?]
  "Set or clear one of the processor's flags, given as its bit."
  (let [flags (get cpu :eflags)]
    (put cpu :eflags (if on? (bit.bor flags flag) (bit.band flags (bit.bnot flag))))))

(fn put-descriptors [cpu address size]
  "Use the table of segment descriptors at `address`."
  (let [table-place (ffi.new :uc_x86_mmr {:base address :limit (- size 1)})]
    (check cpu (cpu.library.uc_reg_write cpu.engine gdtr table-place))))

(fn add-hook [cpu name function ?begin ?end]
  "Call `function` on every event `name`, or only for addresses `?begin` to `?end`."
  (let [{: kind : type : instruction} (. hooks name)
        callback (ffi.cast type function)
        handle (ffi.new "uc_hook[1]")]
    (check cpu (cpu.library.uc_hook_add cpu.engine handle kind (ffi.cast "void*" callback) nil
                                        (or ?begin 1) (or ?end 0)
                                        (ffi.cast :int (or instruction 0))))
    (table.insert cpu.callbacks callback)))      ; or it would be collected as garbage

(fn expect-code [cpu ranges]
  "Say where the program's code is, as `[start end]` ranges; everything else is data. Unicorn looks
for changed code after every write to a page that may hold some: such writes are six times slower."
  (check cpu (cpu.library.uc_ctl cpu.engine use-own-pages (ffi.cast :int 1)))
  (add-hook cpu :page
            (fn [_ address _ entry]
              (let [page (tonumber address)
                    code? (accumulate [found? false _ [start end] (ipairs ranges)]
                            (or found? (and (<= start page) (< page end))))]
                (set entry.address address)
                (set entry.rights (if code? all-rights data-rights))
                true))))

(fn run [cpu address until-address]
  "Run from `address` until `until-address` or `stop`; the library's message if the program broke."
  (let [code (cpu.library.uc_emu_start cpu.engine address until-address 0 0)]
    (when (not= code 0) (ffi.string (cpu.library.uc_strerror code)))))

;; Compiled code may not call into C code that calls back into Lua.
(_G.jit.off run)

(fn stop [cpu]
  "End the current `run` after this instruction."
  (cpu.library.uc_emu_stop cpu.engine))

(fn close [cpu]
  "Give back the memory of a processor that is not used any more."
  (check cpu (cpu.library.uc_close cpu.engine))
  (each [_ callback (ipairs cpu.callbacks)] (callback:free))
  (set cpu.callbacks []))

{: open
 : close
 : map
 : get
 : put
 : put-low
 : put-flag
 : put-descriptors
 : add-hook
 : expect-code
 : run
 : stop
 : general}
