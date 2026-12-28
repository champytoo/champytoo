# ChampyToo

A new version of Championship Manager 97/98 for modern computers, written in [Nim](https://nim-lang.org). It plays by
the rules of the original, v2.93, and was compared with it day by day. You need your own copy of the game: this
repository has none of its files.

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
tools/bin/nim c -r src/champytoo.nim
```

ChampyToo starts without the files of the original, but a new game needs them, with the official patch v2.93. Choose
their folder with `Change Directory` on the first menu. ChampyToo remembers it and only reads the files. You can also
put them into a folder `cm9798-official` in this one.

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
CM9798=work/invented work/bin/champytoo   # after the build above
```

## Change something

`CONTRIBUTING.md` follows one rule through the code, from a yellow card to the page and the tests. `docs/PLAN.md` has
what is done and what comes next, and `docs/DECISIONS.md` why it is made this way.

## License

ChampyToo is free software: you can use it, change it and pass it on under the GNU General Public License, version 3 or
any later version. If you pass on a changed version, its source has to be free in the same way. See `LICENSE`.
`LICENSE-EXCEPTION.md` also allows app stores.

Copyright (C) 2026 Hinrik Örn Sigurðsson and the contributors.

Some files in `assets/` were made by others. `docs/ASSETS.md` says where they are from:

- `assets/fonts/`: fonts from Wine, under the GNU Lesser General Public License, version 2.1 or later, and Adobe's
  Helvetica from X.org, which everybody may use, change and pass on together with its notice.
- `assets/photos/`: a photo by W.carter, who has given up all rights to it (CC0).

This does not cover the original. Championship Manager 97/98 was made by Sports Interactive and published by Eidos
Interactive. Its name, data, pictures and fonts belong to their owners, who have nothing to do with this project.
