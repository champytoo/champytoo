;; style.fnl -- Compile every Fennel file and fail on what AGENTS.md rules out. Opens no window.
;;
;;     fennel --add-fennel-path 'port/?.fnl' tools/style.fnl FILE ...
;;
;; Compiling with the allowed globals finds misspelled names, which LÖVE would only find on getting
;; there. The rest: short names, functions without a docstring, `tset`, renamed exports, a name that
;; hides a required module, `love` outside `app/`, long lines, long functions and long files.

(local fennel (require :fennel))

(local longest-line 100)
(local longest-function 60)
(local longest-file 350)
(local shortest-name 4)
(local short-words
  (collect [_ name (ipairs [:i :j :k :v :x :y :ok :key :row :run :sum :at :to :id :new :old :one
                            :two :max :min :put :get :red :top :low :log :day :age :cup :cpu
                            :ffi :bit :add :end :all :bad :now :act :dos :up :on :x86 :eax :ebx
                            :ecx :edx])]
    (values name true)))
(local module-globals [:jit :bit :arg])

(var problems 0)
(var modules {})            ; the names the current file gives to the modules it requires

(fn report [form message]
  "Print one problem with the place it is at."
  (let [source (or (fennel.ast-source form) form)]
    (set problems (+ problems 1))
    (print (string.format "%s:%s: %s" (or source.filename form.filename "?")
                          (or source.line form.line "?") message))))

(fn strip-marks [name]
  "A name without the marks for maybe-nil, question and warning."
  (-> name (: :gsub "^%?" "") (: :gsub "[?!]$" "")))

(fn field? [form]
  "Is `form` a `(. table key)` target? It names a field, so it binds nothing."
  (and (fennel.list? form) (= "." (tostring (. form 1)))))

(fn check-name [symbol]
  "Report a bound name that is an abbreviation, or that hides a module the file requires."
  (let [name (strip-marks (tostring symbol))]
    (when (and (< (length name) shortest-name) (not (. short-words name))
               (not (name:find "^_")) (not (name:find "[#&.]")))
      (report symbol (.. "`" name "`: use a word for what it holds")))
    (when (. modules name)
      (report symbol (.. "`" name "` hides the module of that name")))))

(fn check-binding [form]
  "Check every name that `form` binds."
  (if (field? form) nil
      (fennel.sym? form) (check-name form)
      (= :table (type form)) (each [_ child (pairs form)] (check-binding child))))

(fn find-last-line [form line]
  "The last line that anything inside `form` is on."
  (accumulate [last line _ child (pairs form)]
    (if (= :table (type child))
        (math.max last (or (. (or (fennel.ast-source child) {}) :line) 0)
                  (if (fennel.sym? child) 0 (find-last-line child last)))
        last)))

(fn check-function [form]
  "Check a function's parameters, docstring and length."
  (let [named? (fennel.sym? (. form 2))
        written? (not (: (tostring (. form 2)) :match "_%d+_$"))    ; or a macro named it
        parameters (. form (if named? 3 2))]
    (when (fennel.sequence? parameters)
      (each [_ parameter (ipairs parameters)] (check-binding parameter)))
    (when (and named? written? (or (not= :string (type (. form 4))) (= nil (. form 5))))
      (report form (.. "`" (tostring (. form 2)) "` has no docstring")))
    (when (and form.line (< longest-function (- (find-last-line form form.line) form.line)))
      (report form (.. "a function of more than " longest-function " lines")))))

(fn check-call [form]
  "Report a `tset` that was written, rather than made by a macro over a longer piece of text."
  (let [head (. form 1)]
    (when (and (fennel.sym? head) (= "tset" (tostring head)) head.byteend
               (= (length "tset") (+ 1 (- head.byteend head.bytestart))))
      (report form "`tset`: write (set (. table key) value)"))))

(fn note-module [form]
  "Remember the name in `(local name (require ...))`, which every later binding would hide."
  (let [required (. form 3)]
    (when (and (fennel.list? form) (= "local" (tostring (. form 1))) (fennel.list? required)
               (= "require" (tostring (. required 1))))
      (set (. modules (tostring (. form 2))) true))))

(fn check-exports [form]
  "Report a local that the module's last form exports under another name."
  (when (and (fennel.table? form) (not (fennel.sequence? form)))
    (each [key value (pairs form)]
      (when (and (fennel.sym? value) (not (fennel.multi-sym? (tostring value)))
                 (not= key (tostring value)))
        (report form (.. "`" (tostring value) "` is exported as `" key "`"))))))

(local rules {:name "style"
              :versions "^1%."
              :destructure (fn [from to]
                             (when (not (and (fennel.list? from)
                                             (= "require" (tostring (. from 1)))))
                               (check-binding to)))
              :pre-fn (fn [form] (check-function form))
              :pre-each (fn [_ _ binding] (check-binding binding))
              :pre-for (fn [_ _ binding] (check-binding binding))
              :call (fn [form] (check-call form))
              :chunk (fn [form] (note-module form) (check-exports form))})

(fn check-text [path text]
  "Check the file's first line, its lines' length and their number."
  (var number 0)
  (each [line (text:gmatch "([^\n]*)\n")]
    (set number (+ number 1))
    (when (< longest-line (utf8.len line))
      (report {:filename path :line number} (.. "longer than " longest-line " characters"))))
  (when (< longest-file number)
    (report {:filename path :line number} (.. "a file of more than " longest-file " lines")))
  (when (not (text:find (.. ";; " (: (path:match "[^/]+$") :gsub "%p" "%%%0") " %-%- ")))
    (report {:filename path :line 1} "the first line does not say what the file is for"))
  (when (text:find "_G%.love")
    (report {:filename path :line 1} "write `love`, not its place in `_G`")))

(fn check-file [path]
  "Compile one file under all the rules."
  (let [file (assert (io.open path))
        text (file:read "*a")
        names (icollect [name (pairs _G)] name)]
    (file:close)
    (set modules {})
    (check-text path text)
    (each [_ name (ipairs module-globals)] (table.insert names name))
    (when (path:find "port/app/" 1 true) (table.insert names :love))
    (let [(ok? message) (pcall fennel.compile-string text
                               {:filename path :allowedGlobals names :plugins [rules]
                                :error-pinpoint false})]
      (when (not ok?) (report {:filename path} message)))))

(each [_ path (ipairs arg)] (check-file path))
(os.exit (if (= 0 problems) 0 1))
