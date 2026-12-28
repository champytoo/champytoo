# Championship Manager 97/98

A new version of the program for modern computers, written in [Nim](https://nim-lang.org). It plays by the rules of the
original, v2.93, and was compared with it day by day. You need your own copy of the game: this repository has none of
its files.

What is new:

- It can be played with a game controller.
- It is fast, also with three leagues.
- It fills a window of any size, always 4:3, with sharp lines and the original's own fonts.
- Bugs of the original are fixed, and what may have been meant is left alone. `docs/DIFFERENCES.md` lists everything
  that a player could notice, and how to get the old way back.
- Saved games of the original can be imported.

So far it was only made for and tried on Macs with Apple's own processors.

## Play

```sh
brew install sdl3 pkg-config
sh tools/setup.sh                                 # Nim and two libraries, into work/
tools/bin/nim c -r src/championship_manager.nim
```

Put the files of the game, with the official patch v2.93, into a folder `cm9798-official` in this one, or into the
folder that the program names when it does not find them. It only reads them.

| Key | |
|---|---|
| F9 | the original's pixels, or the sharper picture |
| F11, Alt+Enter | the whole screen, or a window |
| F12 | saves a picture |

With a controller, the directions jump from button to button, A clicks, and B or Start is "Done".

### Without a copy

There is an invented game, with made-up clubs and people, for trying things out and for tests:

```sh
tools/bin/nim c -r tests/invent.nim work/invented
CM9798=work/invented work/bin/championship_manager   # after the build above
```

## Change something

`CONTRIBUTING.md` follows one rule through the code, from a yellow card to the page and the tests. `docs/PLAN.md` has
what is done and what comes next, and `docs/DECISIONS.md` why it is made this way.
