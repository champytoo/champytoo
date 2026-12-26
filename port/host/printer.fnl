;; printer.fnl -- There is no printer. The original looks for one at three places, then goes on.

(local unicorn (require :host.unicorn))

(local no-printer 0x2900)      ; in the upper byte: no paper, and no answer in time

(fn serve [machine]
  "Answer interrupt 17h."
  (set machine.printer-asked? true)
  (unicorn.put-low machine.cpu :eax no-printer))

{: serve}
