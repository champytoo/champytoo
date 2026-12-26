;; keywords.fnl -- fail on a keyword that a comparison, or the function it is passed to, cannot match.
;;
;;   fennel --add-fennel-path 'port/?.fnl' tools/keywords.fnl CHECKED ... [-- CONTEXT ...]
;;
;; A misspelled keyword is not an error, just a test that is always false. Two checks; CONTEXT
;; (tests, tools) is read for the keywords it names and passes, but its own comparisons are not
;; checked, since a tool compares its command-line arguments, which no source names:
;;   compared, never named -- a keyword an `=`/`not=` takes, or a `case`/`match` pattern holds (at any
;;     depth), must appear somewhere other than such a test. `(= side :hoem)` fails.
;;   passed, never matched -- a keyword passed to a port function whose parameter it compares against
;;     keywords (itself, or by passing it on to a function that does) must be one of them.
;;     `(count-squad team :benhc)` fails: `count-squad` passes `mode` to `count-slots`, which compares it.
;; So a value set needs no table to be checked: its `case` or `=` tests are the declaration. Name
;; every value in them -- `(if (= venue :home) ... away)` rejects `:away`, so write
;; `(case venue :home ... :away ...)`. A parameter is followed through a `let` that binds it, or
;; `(or parameter default)`; one compared with nothing (a field name, a file mode) is not checked.
;; A call resolves to a port function only through a name its file defines with `fn`, destructures
;; from a `require`, or reaches as `module.name` on a required module. Only keyword-shaped strings
;; count, and Lua's type names are exempt. Blind to: a typo that equals another keyword of the set,
;; a function called through a value, and same-named functions (a parameter is checked only when
;; every definition of the name compares it). `tools/check.sh` runs it
;; with `port/test/` as context.

(local fennel (require :fennel))

(local comparisons {:= true :not= true})
(local pattern-forms {:case true :match true})
;; what `type` returns: Lua's own value set
(local type-names {:nil true :boolean true :number true :string true :table true :function true
                   :userdata true :thread true})
(local keyword-shape "^[a-z][a-z0-9?!-]*$")   ; a CLI flag or a test's expected text is not a keyword

(fn keyword? [value]
  "Whether `value` is a keyword-shaped string that is not one of Lua's type names."
  (and (= :string (type value)) (value:find keyword-shape) (not (. type-names value))))

(fn form? [value]
  "Whether `value` is a list or table to walk into, rather than a string, number or symbol."
  (and (= :table (type value)) (not (fennel.sym? value))))

(fn head-name [form]
  "The name of `form`'s head symbol, or nil when `form` is not a list headed by a symbol."
  (when (and (fennel.list? form) (fennel.sym? (. form 1)))
    (tostring (. form 1))))

(fn slot [name i]
  "The key for parameter `i` of function `name`."
  (.. name "/" i))

(fn require? [form]
  "Whether `form` is a `(require ...)` call."
  (= :require (head-name form)))

(fn find-scope [forms]
  "The names a file's calls can reach a port function through: `functions`, the `fn` names it
defines or destructures from a `require`, and `modules`, the locals it binds to a `require`."
  (let [scope {:functions {} :modules {}}]
    (fn visit [form]
      "Add the names `form` and its children bind to `scope`."
      (let [name (head-name form)
            target (. form 2)]
        (when (and (= name :fn) (fennel.sym? target))
          (set (. scope.functions (tostring target)) true))
        (when (and (or (= name :local) (= name :let)) (require? (. form 3)))
          (if (fennel.sym? target) (set (. scope.modules (tostring target)) true)
              (form? target) (each [_ field (pairs target)]
                               (when (fennel.sym? field) (set (. scope.functions (tostring field)) true))))))
      (each [_ child (pairs form)]
        (when (form? child) (visit child))))
    (each [_ form (ipairs forms)] (visit form))
    scope))

(fn resolve [form scope]
  "The port function `form` calls, by name, or nil: a special form, a macro, a method call, a
library or a local value is not one."
  (let [name (head-name form)
        (module field) (when name (name:match "^([^.:]+)%.([^.:]+)$"))]
    (if (not name) nil
        module (when (. scope.modules module) field)
        (. scope.functions name) name)))

;; `named`: every keyword mentioned other than as a tested value. `comparisons` and `arguments`: the
;; sites to check. `params`: per function name, one list per definition of its plain-symbol
;; parameters (false for a destructured one). `compares`: per "name/i", the keywords parameter i is
;; tested against. `forwards`: per "name/i", the "callee/j" slots it is passed on to.
(fn new-findings []
  "The empty record `walk` fills."
  {:named {} :comparisons [] :arguments [] :params {} :compares {} :forwards {}})

(fn add-to [findings field key value]
  "Set `value` in the set `findings.field` keeps under `key`."
  (let [sets (. findings field)]
    (set (. sets key) (or (. sets key) {}))
    (set (. sets key value) true)))

(fn note-pattern [pattern file line findings]
  "Record each keyword in a `case`/`match` pattern, at any depth, as a comparison; skip its symbols."
  (if (keyword? pattern)
      (table.insert findings.comparisons {:value pattern : file : line})
      (form? pattern)
      (each [key child (pairs pattern)]
        (when (= :string (type key)) (set (. findings.named key) true))
        (note-pattern child file line findings))))

(fn parameter-index [value function]
  "The index of the parameter `value` names, directly or as `(or parameter default)`, or nil."
  (if (fennel.sym? value) (. function.index-of (tostring value))
      (= :or (head-name value)) (parameter-index (. value 2) function)))

(fn note-aliases [form function]
  "Make each name a `let`/`local` binds to a parameter (or `(or parameter default)`) stand for it."
  (let [name (head-name form)
        bindings (if (= name :let) (. form 2) (or (= name :local) (= name :var)) [(. form 2) (. form 3)])]
    (when (fennel.sequence? bindings)
      (for [i 1 (length bindings) 2]
        (let [target (. bindings i)
              index (parameter-index (. bindings (+ i 1)) function)]
          (when (and index (fennel.sym? target))
            (set (. function.index-of (tostring target)) index)))))))

(fn note-parameter-use [form function scope findings]
  "Record what `form` does with `function`'s parameters: tests them against keywords, or passes them
on to another port function."
  (note-aliases form function)
  (let [name (head-name form)
        index-at (fn [value] (and (fennel.sym? value) (parameter-index value function)))
        target (resolve form scope)]
    (if (. comparisons name)
        (let [subject (accumulate [found nil i value (ipairs form)] (or found (and (> i 1) (index-at value))))]
          (when subject
            (each [_ value (ipairs form)]
              (when (keyword? value) (add-to findings :compares (slot function.name subject) value)))))
        (. pattern-forms name)
        (let [subject (index-at (. form 2))]
          (when subject
            (for [i 3 (length form) 2]
              (when (keyword? (. form i)) (add-to findings :compares (slot function.name subject) (. form i))))))
        target
        (for [j 2 (length form)]
          (let [i (index-at (. form j))]
            (when i (add-to findings :forwards (slot function.name i) (slot target (- j 1))))))))
  (each [_ child (pairs form)]
    (when (form? child) (note-parameter-use child function scope findings))))

(fn note-function [form scope findings]
  "Record a named `fn`'s parameters and what its body does with them."
  (let [name (tostring (. form 2))
        params (icollect [_ param (ipairs (. form 3))] (if (fennel.sym? param) (tostring param) false))
        index-of (collect [i param (ipairs params)] (when param (values param i)))]
    (set (. findings.params name) (or (. findings.params name) []))
    (table.insert (. findings.params name) params)
    (for [i 4 (length form)]
      (when (form? (. form i)) (note-parameter-use (. form i) {: name : index-of} scope findings)))))

(fn walk [form file checked? scope findings]
  "Record in `findings` what `form` and its children compare, pass, name and define."
  (let [name (head-name form)
        line (or form.line "?")
        target (resolve form scope)
        tested {}]
    (when (and (= name :fn) (fennel.sym? (. form 2)) (fennel.sequence? (. form 3)))
      (note-function form scope findings))
    (when (. comparisons name)
      (for [i 2 (length form)]
        (when (keyword? (. form i))
          (set (. tested i) true)
          (when checked? (table.insert findings.comparisons {:value (. form i) : file : line})))))
    (when (. pattern-forms name)
      (for [i 3 (length form) 2]
        (set (. tested i) true)
        (when checked? (note-pattern (. form i) file line findings))))
    (when target
      (for [i 2 (length form)]
        (when (keyword? (. form i))
          (table.insert findings.arguments {:value (. form i) :callee target :position (- i 1) : file : line}))))
    (each [key child (pairs form)]
      (when (not (. tested key))
        (if (= :string (type child)) (set (. findings.named child) true)
            (form? child) (walk child file checked? scope findings)))
      (when (= :string (type key)) (set (. findings.named key) true)))))

(fn find-accepted [findings]
  "Map \"name/i\" to the keywords parameter i of `name` accepts: those it is tested against, and those
of every slot it is passed on to. A slot is left out when it accepts none, or when some definition
of `name` has no plain parameter i."
  (let [accepted {}]
    (fn gather [key seen]
      "The keywords slot `key` accepts, skipping the slots in `seen`, which it extends."
      (let [keywords {}]
        (when (not (. seen key))
          (set (. seen key) true)
          (each [keyword (pairs (or (. findings.compares key) {}))] (set (. keywords keyword) true))
          (each [target (pairs (or (. findings.forwards key) {}))]
            (each [keyword (pairs (gather target seen))] (set (. keywords keyword) true))))
        keywords))
    (each [name definitions (pairs findings.params)]
      (for [i 1 (accumulate [most 0 _ params (ipairs definitions)] (math.max most (length params)))]
        (let [keywords (gather (slot name i) {})
              every-plain? (accumulate [plain? true _ params (ipairs definitions)] (and plain? (not= false (. params i)) (not= nil (. params i))))]
          (when (and every-plain? (next keywords))
            (set (. accepted (slot name i)) keywords)))))
    accepted))

(fn find-problems [findings]
  "Each `[file line message]` for a keyword that cannot match."
  (let [accepted (find-accepted findings)
        problems []]
    (each [_ {: value : file : line} (ipairs findings.comparisons)]
      (when (not (. findings.named value))
        (table.insert problems [file line (.. "`:" value "` is only ever compared against -- a typo, or a value nothing passes")])))
    (each [_ {: value : callee : position : file : line} (ipairs findings.arguments)]
      (let [?keywords (. accepted (slot callee position))]
        (when (and ?keywords (not (. ?keywords value)))
          (let [names (icollect [keyword (pairs ?keywords)] (.. ":" keyword))]
            (table.sort names)
            (table.insert problems [file line (.. "`:" value "` is passed to `" callee "`, which only matches "
                                                  (table.concat names " "))])))))
    problems))

(fn read-forms [file]
  "Every top-level form `file` parses to."
  (let [text (with-open [handle (assert (io.open file))] (handle:read :*a))]
    (icollect [ok form (fennel.parser text file)] (when ok form))))

(fn main [args]
  "Walk CHECKED and CONTEXT; print each keyword that cannot match, and exit 1 on any."
  (let [findings (new-findings)]
    (var checked? true)
    (each [_ file (ipairs args)]
      (if (= file "--")
          (set checked? false)
          (let [forms (read-forms file)
                scope (find-scope forms)]
            (each [_ form (ipairs forms)] (walk form file checked? scope findings)))))
    (let [problems (find-problems findings)]
      (each [_ [file line message] (ipairs problems)]
        (print (string.format "%s:%s: %s" file line message)))
      (os.exit (if (= 0 (length problems)) 0 1)))))

(main arg)
