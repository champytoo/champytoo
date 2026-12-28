# Playing ChampyToo

The [README](../README.md) says how to start the game. This page has what the manual of the original cannot tell you.

## Keys

| Key | |
|---|---|
| `*` | ends the game, and keeps it for `Restore Game`; when you type a text, it is a letter like any other |
| F9 | changes between the sharper picture and the original's own pixels |
| F11, Alt+Enter | changes between the whole screen and a window |
| F12 | saves a picture of the game |

You can also play with the keyboard alone. These keys do what the buttons of a [controller](#controller) do:

| Key | Button | |
|---|---|---|
| arrows | directions | jump from button to button |
| Enter | A | left mouse button |
| Backspace | X | right mouse button |
| Delete | B | goes one step back |
| Escape | Start | goes back to the main menu |
| Page Up, Page Down | L1, R1 | turn to the page before or after |
| Home, End | L2, R2 | go to the top or the bottom of a column |
| space bar | Y | during a match, changes how fast it goes |

As long as you use the mouse, Enter presses `Done`, as in the original. It becomes the left mouse button when you use
the arrows or one of the other keys, except for the space bar and Escape. When you move the mouse, it is `Done` again.
While you type a text, Enter accepts it, Backspace deletes a letter, and the arrows and Delete do nothing. On a Mac
without a Delete key of its own, press Fn and Backspace.

When you hold down a `-` or `+` button on a page, it goes on counting. `Print` does nothing, since there is no printer.

## Controller

| On the controller | On a page | While you type |
|---|---|---|
| directions | jump from button to button | up and down change the letter, right adds one, left deletes one |
| left stick | moves the pointer | |
| A | left mouse button; hold it and move to drag | accepts the text |
| X | right mouse button | |
| Y | during a match, changes how fast it goes | adds a space |
| B | goes one step back | cancels |
| Start | goes back to the main menu | accepts the text |
| L1, R1 | turn to the page before or after, on a screen with several pages | |
| L2, R2 | in a list, go to the top or the bottom of the column that you are in | |

Each press of Y, or of the space bar, leads to the next speed: normal, 3, 6 and 12 times as fast, and then normal again.
The page says for a moment which one it is. The next match begins with the speed that you used last.

B leads back from every page that you have opened yourself, such as from the page of a player to his team, and from
there to the main menu. It cancels where a page has `Cancel`, and answers a question with `No`. On the main menu, and on
pages that the game shows by itself, such as results and news, it does nothing. There you go on with `Done`.

Start, and Escape on the keyboard, lead back to the main menu at once from any page that you have opened from there.
They also cancel what you do on that page. Elsewhere, such as in the first menus or after a match, they do the same as
B.

If a page has no buttons, such as the logos, you can go on with A, B or Start, or with Enter. When you select something
with the controller or the arrow keys, it glows until you move the mouse.

If you use the directions, something fitting is selected when a new screen comes:

- in a list the first entry, such as the first team, and in the squad of your own team the box for the number of the
  first player;
- in the main menu `Done`, and in other menus the first button;
- where you decide about something, what changes nothing, such as `No`;
- on other screens `Done`.

At the end of a list the directions lead to the buttons beyond it. If there are none on that side, they lead to the
other end of the list, such as from the last column to the first.

When you turn the pages with L1 and R1, the same place in the list stays selected. If the last page is too short for
that, its last entry is, and when you turn back you are where you were.

When you come back to a screen, what you had selected there is selected again. That lasts until you are in the main
menu. If you have used the left stick last, the pointer stays where it is.

## Numbers of the shirts

On the page of your squad you can drag a number to a player, as in the original. When a player has no number, you can
also click the box in front of his name. Then he gets the lowest number that is free. A right click on the box, or X on
a controller, takes his number away.

## The files of the original

ChampyToo starts without them, and then shows a photo of its own. To begin a new game you need `TMDATA.DB1`,
`PLAYERS.DB1` and `MGDATA.DB1`. Choose `Change Directory` on the first menu and say which folder they are in. ChampyToo
remembers the folder. If the photos of the original are there too, ChampyToo uses those. It always has its own fonts.

## Game options

`Game Options` is on the first menu, and in a game in `Save Game & Options`. ChampyToo remembers what you choose there.

- **Pay rises after success.** Some contracts promise a rise for a trophy or a promotion. With `Small` it is always £100
  a week, as in the original. With `Full` it depends on the standard of the competition. It can be up to £8,000 a week
  for the Champions League, but never more than three times the wage. Then success is expensive, and the game is harder.
  You choose this for new games. When a game has begun, you can only see what was decided.
- **Fade between photos.** If this is `On`, the screen goes dark for a moment when there is another photo behind the
  next page, as in the original. It is `Off` at first, because pages come sooner without it. You can change it at any
  time.
- **Speed of matches.** This is how fast a match goes that you watch, with its comments. The original has the first two
  speeds, and begins each half with `Normal`. You can change it at any time, also during a match.

## Saved games

ChampyToo never writes into the folder with your copy of the original. On a Mac, saved games and pictures go to
`~/Library/Application Support/champytoo`.

- **Autosave.** The game is also kept every five minutes, after each save and when the program ends. `Restore Game`
  offers this copy beside your own saves, unless you have saved something else in its slot since then. You go on from
  the last main menu or the last step of a day. So if you were in the middle of a match, you play it again.
- **Games of the original.** Choose `Import Game` on the first menu to go on with a saved game of version 2.81 or 2.93.
  ChampyToo looks in your copy of the original, or in any other folder that you name, and only reads the files. Version
  2.81 did not record the most that each club pays a player, so these records begin anew.

## Options

Write options after the name of the program, for example `work/bin/champytoo --no-glow`.

| Option | |
|---|---|
| `--no-glow` | nothing glows around what the controller has selected |
| `--light-mixing=0.5` | for Macs, from 0 to 1; if it is lower, edges are sharper, but thin light letters get darker |
| `--keep-bug=NAME` | brings back a mistake of the original; you can give it several times |

`--light-mixing` only matters if the picture is not exactly two, three or more times as large as the original's.

[FIXES.md](FIXES.md) has the names of all mistakes that matter for the game. These others only change what a page shows:

| Name | What it brings back |
|---|---|
| `nameless-mood` | a player's own page shows `-` for the worst form and morale, not `Very Poor` and `Very Low` |
| `empty-career-page` | an empty page comes after a career that fills its pages |
| `wrong-place-endings` | places in a table are written `111st`, `112nd` and `113rd` |
| `dead-competition-button` | a competition's button on a squad's page does not work when two competitions are open |
| `no-dutch-draw` | the Dutch Cup has no `Draw` button |
| `comment-traces` | after a long comment on a match, a thin black line stays at the right edge |
| `joined-game-title` | the title above the slots is `EnglishGame`, without the space |
| `wrong-space-message` | when you answer `No` to losing the game in a slot, the game says that the hard disk is full |
