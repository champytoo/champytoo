# Differences from the original

What a player of the original could notice, one entry each: what happens now, what the original did,
why it changed, and the setting that restores it if there is one.

## Controller

- **The game can be played with a game controller.** The original only knew mouse and keyboard. The
  directions jump from button to button on the screen and the left stick moves the pointer. A and X are
  the left and right mouse buttons; hold A while moving to drag. B and Start press the screen's Done, or
  leave a page without buttons, such as the logos.
  While typing, up and down change the letter, right adds one, left deletes one, A accepts and B cancels.

## Keys

- **`*` and `&` do nothing.** In the original `*` ended the game at once, without saving, even while
  typing a name, and `&` wrote a file into the game's folder. Both look like leftovers from
  development.

- **`Print` does nothing.** On league tables and some other pages the original printed on a printer.
  There is none now, and like the original without one, the game just goes on.

## Squad

- **A player who loses his shirt number shows `---` like the others without one.** The original wrote a
  shorter `--` until the page was opened again.

## Tactics

- **A button held while the page opens does not click there.** The original took it for a second click.

## Transfers

- **`Month >>` shows the right year.** The lists hold the last twelve months, so after this month come
  those of last year. The original wrote this year behind them, as if they were still to come.
  `--keep-bug=wrong-transfer-year` restores it.

- **The search finds the ages on its button.** In the original `Age 15-19 yrs` found players up to 21,
  `15-24` those from 19 to 25, `20-29` up to 30 and `25-29` up to 32.
  `--keep-bug=wrong-search-ages` restores it.

- **While `Remove` is on, a click on a name in the shortlist only asks about removing him.** If another
  page had been open in between, the original showed the player's own page first.

## Files

- **The game's own folder is never changed.** Saves and everything else the original writes go to the
  app's save folder (`original/` inside it). The original wrote next to its own files.

- **The game goes on where the window was closed.** The original lost everything since the last save.
  Now the game in progress is also kept every five minutes and after each save, in `autosave`, apart
  from the player's own saves. Quitting inside the game ends it as before, and the next start shows the
  front menu. `--no-resume` starts at the front menu too; what was kept is then in `autosave.old`.

- **Restoring a save keeps everyone's name.** The original loses names that were added late: a new
  game has over 37,000, and a manager or player whose first or last name is past number 32767 comes
  back without it. That always hits a first name the player makes up. `--keep-bug=lost-names`
  restores it.

## Window

- **Photos are smoothed.** The original drew 640x480 pixels. The window draws the same page at its own
  resolution: photos are smoothed, slanted lines are straight, and text keeps the game's own pixel
  fonts. Pages no longer fade in and out. F9 changes between this and the original's own pixels.
- **The picture is scaled to the window, always 4:3.** F11 or Alt+Enter fills the screen, and F12
  saves a picture.
- **A page appears when it is finished.** The original drew straight onto the screen, so that its
  drawing could be seen. When it computes for longer than a tenth of a second, what it has drawn so far
  is shown.
- **A busy pointer appears while the original computes.** It used to leave its arrow standing still.
