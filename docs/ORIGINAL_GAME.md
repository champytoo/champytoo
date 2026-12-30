# The original game

This page has what we know about Championship Manager 97/98 and its program. It helps if you want to look something up
there, and [CONTRIBUTING.md](CONTRIBUTING.md#working-with-the-original) says how to do that.

ChampyToo follows v2.93. This is the version of the CD with the official patch of March 1998.

## The program

- `CM2E16.EXE` is a flat 32-bit program for DOS/4GW, made with Watcom C++. Its code begins at 10000 and its data at
  E0000. It has 1,206 functions. Of these, 858 are the game's own, and the rest came with the compiler.
- `random(n)` at 1E3C8 is `rand() % n`, with Watcom's generator at BE27E. The rules and the looks share its numbers:
  14D48 picks a photo when some pages open, and 13714 draws while something is dragged. The comparisons do the same, but
  in ChampyToo the looks have a generator of their own.
- Dozens of routines compute with the more exact numbers of the x87. ChampyToo matches that where it changes a result.
- When two are equal, the order after sorting depends on how the original sorts. ChampyToo sorts in the same way
  (`src/sim/lists.nim`), or the tables of leagues would differ.

## The pages

- The pages were laid out by hand for 640x480. Their fonts have fixed pixels, and belong to Microsoft and others.
- All that can be clicked goes through one table at A0606C, which 13CE0 looks at.
- A page can change the game. For example, a player can get unhappier when somebody looks at him. This is one of the
  [fixes](FIXES.md) in ChampyToo.

## Saved games

- A saved game is a picture of the program's memory. That is why the original has so many limits.
