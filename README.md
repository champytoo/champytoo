# ChampyToo

ChampyToo is a new version of Championship Manager 97/98 for modern computers, written in [Nim](https://nim-lang.org).
It plays by the rules of the original, v2.93, and we compared the two day by day. You need your own copy of the game,
because this repository has none of its files.

What is new:

- You can play it with a game controller.
- It is fast, and one game can have the leagues of all nine countries. The original had room for three.
- It fills a window of any size, always 4:3, with sharp lines, and it looks like the original.
- Clear bugs of the original are fixed. If the makers may have meant something, it is left alone.
  [The list of fixes](docs/FIXES.md) also says how to get the old way back.
- The game goes on after 2026, there is an autosave, and you can import saved games of the original.

## Install

Download the file for your computer from the [latest release](https://github.com/champytoo/champytoo/releases/latest):

- **Mac** (macOS 11 or later): the `.dmg`. Open it and drag ChampyToo to your applications. Your Mac does not know who
  made it, and refuses to open it the first time. Then open System Settings, Privacy & Security, scroll down, and press
  "Open Anyway".
- **Windows** (10 or later): the `.zip`. Unpack it and start `ChampyToo.exe`. If Windows warns you, press "More info"
  and "Run anyway".
- **Linux and Steam Deck**: the `.AppImage`, with `x86_64` in its name for most computers and `aarch64` for those with
  an ARM processor. Allow it to run in its properties, or with `chmod +x`, and start it.

ChampyToo starts without the files of the original, but you need them to begin a new game. Choose `Import Game Data` on
the first menu and go to their folder. ChampyToo copies what it needs, and never changes the files. The best database is
that of the official patch v2.93, but the one from the CD works too, and so do
[other databases](docs/PLAYING.md#other-databases), such as one for 2026/27.

[Playing ChampyToo](docs/PLAYING.md) has the keys, the controller, the options, and how to import a saved game.

We have played it on Macs with Apple's own processors, on a Steam Deck, and on a Retroid Pocket Nova with Linux. On
other computers it is new, so please [tell us](https://github.com/champytoo/champytoo/issues/new/choose) what does not
work.

ChampyToo does not look for new versions. If you want to hear of them, press "Watch" at the top of
[this page](https://github.com/champytoo/champytoo), then "Custom", and choose "Releases". You need an account on GitHub
for that. [Changes](docs/CHANGES.md) says what is new in each. Your saved games stay when you replace the program.

## Build it yourself

On a Mac, with [Homebrew](https://brew.sh):

```sh
brew install sdl3 pkg-config
sh tools/setup.sh                                 # Nim and two libraries, into work/
tools/bin/nim c -r src/champytoo.nim
```

A program that you have built also finds the original's files in a folder `cm9798-official` in this one.

You can also try it [without a copy of the original](docs/CONTRIBUTING.md#from-a-clone-to-a-running-game), with made-up
clubs and people.

## Change something

You are welcome to do that. You do not need to know Nim or own the original to begin. ChampyToo is written with the
help of an AI, Claude, as its commits say.

- [Contributing](docs/CONTRIBUTING.md) leads from a clone to a first change, and has the guidelines and commands.
- [The plan](docs/PLAN.md) has what comes next, and what is wanted.
- [Decisions](docs/DECISIONS.md) says why it is made this way.
- [Releasing](docs/RELEASING.md) is about the packages for each system.
- [Security](docs/SECURITY.md) says how to report a danger to players in private.
- [Working with the original](docs/ORIGINAL.md) is for looking up what the original does, and comparing with it.

## License

ChampyToo is free software: you can use it, change it and pass it on under the GNU General Public License, version 3 or
any later version. If you pass on a changed version, its source has to be free in the same way. See [LICENSE](LICENSE).
[An additional permission](LICENSE-EXCEPTION.md) also allows app stores.

Copyright (C) 2026 Hinrik Örn Sigurðsson and the contributors.

Some files in `assets/` were made by others. [Assets](docs/ASSETS.md) says where they are from:

- `assets/fonts/`: fonts from Wine, X.org, Liberation, Noto and DejaVu. Each has a license of its own. The texts of
  these licenses are beside the fonts.
- `assets/photos/`: a photo by W.carter, who has given up all rights to it (CC0).

This does not cover the original. Championship Manager 97/98 was made by Sports Interactive and published by Eidos
Interactive. Its name, data, pictures and fonts belong to their owners, who have nothing to do with this project.
