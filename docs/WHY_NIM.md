# Why Nim?

This game is written in the [Nim programming language](https://nim-lang.org/). How did I land on that choice? Well, my
main criteria for a language were:

## Readable

I wanted to produce the most readable and understandable source code of the game that is possible, to invite people to
understand and contribute. So the language needed to be expressive and precise in a way that benefits a game that is
heavy on rules and text, without being too verbose. I also wanted automatic memory management so that the code does not
have to focus too much on ceremony.

## Portable

In this day and age there is no reason why a game like this shouldn't be portable to every system out there. The
language and its toolchain should make that easy. An ahead-of-time compiled language with no runtime to ship would
be a good fit.

## Performant

Until now, my preferred CM2 version has actually been the 96/97 one because it runs faster than 97/98. But it could
stand to be a bit faster still, for better flow. I don't want to have to wait periodically for matches to be simulated.
The reimplementation should be fast enough for this to be a non-issue, even with all 9 leagues active.

## Narrowing it down

The language shortlist: **Rust, Go, Odin, Nim, Fennel**

I had not actually used Nim for a project before. In fact, at the start of this project I was using **Fennel** with LÖVE
and LuaJIT. I moved away from it because I foresaw that it wouldn't give me top-tier performance for this use case,
especially on systems where the use of a JIT is restricted (e.g. iOS). Fennel's semantics and syntax are also not so
strict or expressive, so it doesn't scale very well (without a bunch of custom macros) to a heavily rule-based game.

If the game would have any appreciable amount of physics or graphics, I'd lean toward **Odin**, as it seems well suited
to such games and has good gamedev mindshare. But since we don't have those, Odin's manual memory management makes for
unnecessarily verbose code.

For a similar reason, I think **Rust** is not the best fit. Since we don't need strict latency, safety, and memory
guarantees, that language imposes a lot of ceremony on the programmer of this type of game (with one large state
that nearly every rule changes) without much benefit.

**Go** has automatic memory management, but the language and type system fall quite short in the expressiveness
department. For this type of game the code would be verbose and it would be harder to maintain correctness.

That leaves **Nim**. It compiles to efficient and portable C so it can run fast anywhere and use any C library. It
manages memory for you, and it's expressive and succinct in just the right way so that the code is short and clean,
while still having good strictness guarantees to avoid mistakes.

## Caveats

I do perceive a few downsides with Nim:

- If you're not careful, you can end up unnecessarily copying data without realizing it. I have
  [a tool](../tools/checks/copies.py) which helps catch this in the code.
- References can be `nil`, unlike in some languages such as Rust.
- Nim has quite a few language constructs. That makes it expressive, but also more work to learn.
- Nim's community is small, which means fewer resources for it are available, and fewer contributors would already know
  the language.
