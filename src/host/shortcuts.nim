## Faster ways through the original's slowest loops, with exactly the same results.

import computer, history_shortcuts, name_choice_shortcuts, name_shortcuts, sort_shortcuts

proc takeShortcuts*(computer: Computer) =
  ## Take all of them from now on.
  computer.takeNameShortcuts
  computer.takeSortShortcuts
  computer.takeHistoryShortcuts
  computer.takeNameChoiceShortcuts
