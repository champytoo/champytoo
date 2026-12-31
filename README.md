# <img src="assets/icon/champytoo.png" alt="Football icon" width="36"> ChampyToo

This is a modern reimplementation of the DOS game
[Championship Manager 97/98](https://en.wikipedia.org/wiki/Championship_Manager:_Season_97/98) and a love letter to the
CM2 series. The aim is to offer the best way to play the game, as well as making it more accessible, studiable, and
extensible by the fans.

<p align="center">
  <img src="assets/screenshots/squad.webp" alt="Choosing the team for a match of Liverpool" width="32%">
  <img src="assets/screenshots/match.webp" alt="A match with a goal for Liverpool" width="32%">
  <img src="assets/screenshots/display_options.webp" alt="The options for the display" width="32%">
</p>

## Highlights

- Runs natively on Windows, macOS, Linux, and Android (download it
  [here](https://github.com/champytoo/champytoo/releases)).
- About 100x faster than the original in DOSBox at full speed.
- Faithfully reproduces the original game, ensured with thorough automated testing against the original.
- Almost 100 bugs and balance issues of the original have been fixed (see [FIXES.md](docs/FIXES.md)).
- Classic CRT look and crisp visuals on any device (including non-integer scaled resolutions) thanks to a bespoke CRT
  shader and customized fonts.
- Deeply integrated support for controller, keyboard, and touch input, as well as expanded mouse controls.
- Support for any season and feature of CM2, including commentary and the editor. You can import your saves from any CM2
  version.
- More content: play with extra commentary from the original game that was never used, or play with more players
  from the database than a typical game imports.
- Lifts the limitations of the original game, without a performance hit:
  - Play all leagues simultaneously
  - Have as many managers as you like
  - Games can go on forever, not just until 2026
  - All club/player/manager history is preserved in your save
  - Many more saved games allowed
- Extensible design: open to new translations, community databases, and new features.
- Free software made of readable, well-tested code. Contributions welcome!

## Installation

Get the latest version from the [Releases page](https://github.com/champytoo/champytoo/releases).

For the full experience, you'll need the original files from one of the CM2 games. They are considered abandonware, so
you can find them by searching online for "cm9798 abandonware" or "championship manager 2 abandonware".

To add the original files, choose `Import Game Data` in the first menu, and then the folder, ZIP file or ISO file
that has them.

You can play the game without any files from the original, using community-made database files. It will then play with
the one background photo distributed with the game.

![Navigating the game with the D-pad on a Retroid Pocket Nova handheld](assets/videos/nova_dpad.webp)

## Planned features

- iOS release
- New language translations
- Any other cool feature you think of. Feel free to make a
  [feature request](https://github.com/champytoo/champytoo/issues/new)

## How does it work?

See [docs/TECHNICAL_DETAILS.md](docs/TECHNICAL_DETAILS.md) on how I created it, and which decisions I made on the
design.

## AI disclosure

This project would not have been possible for me without AI coding assistance. I'm an experienced programmer, but I
don't have a background in reverse-engineering, nor the time required to bootstrap a project of this scale by hand.
Therefore, most of the code so far has been written with Claude Opus 5.6 on high effort.

That being said, the technical decisions on the programming language, code structure, and such, have all been made with
the aim to make it as easy as possible for people to read and understand the code, and to contribute to the project.
Finding out more deeply how the game works was a big motivator for creating it.

Furthermore, all the prose and documents here are either written by or heavily edited for readability by me, because
they are intended for human eyes.

## Contributing

Contributors are very welcome. Check out [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) for details.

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
