;; shortcuts.fnl -- Faster ways through the original's slowest loops, with exactly the same results.

(local name-shortcuts (require :host.name-shortcuts))
(local sort-shortcuts (require :host.sort-shortcuts))
(local history-shortcuts (require :host.history-shortcuts))
(local name-choice-shortcuts (require :host.name-choice-shortcuts))

(fn install [machine add-hook]
  "Take the shortcuts from now on. `add-hook` connects a function to a listing address."
  (each [_ {: shortcuts} (ipairs [name-shortcuts sort-shortcuts history-shortcuts
                                     name-choice-shortcuts])]
    (each [address shortcut (pairs shortcuts)]
      (add-hook address (fn [] (shortcut machine))))))

{: install}
