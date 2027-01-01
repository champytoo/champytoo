# Releasing

`tools/packages/` makes a package for each system in `work/release/`. Each has one program with everything in it, and
the licenses of all parts. All but the first need Docker, on any computer.

| Package | Command |
|---|---|
| Mac, from macOS 11, Apple and Intel: `.dmg` | `sh tools/packages/macos.sh`, on a Mac |
| Linux with glibc 2.31 or later, x86-64 and ARM64: `.AppImage` | `sh tools/packages/linux.sh amd64`, or `arm64` |
| Windows 10 or later, x86-64: `.zip` | `sh tools/packages/windows.sh` |
| Android 8 or later, ARM64: `.apk` | `sh tools/packages/android.sh` |

`sh tools/packages/try.sh PACKAGE` starts one for ten seconds, without a window, and says whether it runs. It cannot do
that with the one for Android. SDL, Nim and the compilers have a fixed version and a checksum. To move to a newer
Debian, change the checksum of its image and the day of its packages together, in the three files `*.Dockerfile`.

## Step by step

1. Raise the version in `champytoo.nimble`. Put it, with today's date and the address of its page, into `<releases>` of
   `tools/packages/io.github.champytoo.champytoo.metainfo.xml` too.
2. Describe in [CHANGES.md](../CHANGES.md) what this release changes for players. Nothing else goes there. Changes since
   the last release may already be under "Unreleased". Replace that heading with the version and today's date, such as
   `## 0.9.1 (2027-01-31)`. Its part about a version becomes the text of the release on GitHub, and
   `tools/packages/notes.py` adds how to install the game. `git log v0.9.0..` lists all changes since a version.
3. Look whether the fields of saved games have changed since the last one in `tests/saves/`. This command tells, with
   the version of that one: `git diff --stat v0.9.0 -- tests/saves/names.txt`. If they have, keep a saved game of this
   version for the tests of later ones: `tools/bin/nim c -r tests/record/keep_saves.nim 1.0`, with the version. Then let
   `tests/alone/toldersaves.nim` open it too.
4. Run `sh tools/check.sh` with a copy of the original, commit and push.
5. Try the packages, but only if something about them has changed since the last release, or code that differs between
   systems. This command shows changes to the packages:
   `git diff --stat v0.9.0 -- tools/packages tools/setup.sh .github/workflows/release.yml`, with the version of that
   release. The new version in the metainfo file doesn't count. For the trial, on GitHub choose Actions, "Release", "Run
   workflow". This makes all packages but the one for Macs, and starts each except the one for Android. If code that
   differs between systems has changed, tick "Run the tests too". Then the tests that need no original run on Linux and
   Windows as well, which takes about 14 minutes. The trial publishes nothing. The packages are at the bottom of the
   page of that run, for three days. Make and try the package for Macs with the commands above. If nothing of this has
   changed, go on with the next step.
6. Set the tag and push it: `git tag v0.9.0 && git push origin v0.9.0`. The workflow then makes the packages again,
   starts them as in the trial, but without the tests, and puts them on a **draft** of a release, which only you see.
   The one for Macs is missing there, because GitHub often has no free Mac.
7. Run `sh tools/packages/add_mac.sh` on a Mac right away. It makes that package, tries it, waits for the draft, and
   adds it there.
8. Play with each package that you can, because the workflow only sees that a program starts. Then press "Publish
   release".

If something fails after the tag is there, repair it, and use the next version. A tag that others may have seen should
not move.

## Signing

**Android** needs a signature, and anybody can make the key. A player can only install a new version over the old one if
both have the same key. So releases need one that is never lost or published. Until the workflow has it, it leaves out
the package for Android. This makes a key, and gives it to the workflow:

```sh
ANDROID_KEY=~/champytoo-android-key sh tools/packages/android.sh     # makes the key first, and then a package with it
base64 -i ~/champytoo-android-key/key | gh secret set ANDROID_KEY
gh secret set ANDROID_KEY_PASSWORD < ~/champytoo-android-key/password
```

Keep a copy of that folder where it is safe. Google also wants to
[know who makes a program](https://developer.android.com/developer-verification), from 2027 on in most countries.

**Mac and Windows** warn the player, because nobody vouches for the program. For a Mac that ends with the
[Apple Developer Program](https://developer.apple.com/programs/enroll/) (99 USD a year), which shows the legal name of a
person. Run `SIGN_AS="Developer ID Application: ..." sh tools/packages/macos.sh`, then `xcrun notarytool submit` and
`xcrun stapler staple` with the `.dmg`. Nobody has tried this yet. For Windows,
[SignPath](https://signpath.org/terms.html) signs free software for nothing once a project is known. Even then Windows
goes on warning until many have downloaded the program.

## Flathub and Homebrew

Both wait until the project has more players.

- **[Flathub](https://docs.flathub.org/docs/for-app-authors/requirements)** wants the recipe for the package, and the
  request to take it, to be made without any help of an AI. The use of AI in the program has to be disclosed. A trial
  package worked with the runtime `org.freedesktop.Platform` 26.08, which has SDL. It needs to read the player's home
  folder (`--filesystem=home:ro`), and the metainfo needs screenshots, which must be of the invented game.
- **[Homebrew](https://docs.brew.sh/Package-Acceptance-Policy)** asks for 225 stars, and for an app that Apple has
  checked. A repository of our own, `champytoo/homebrew-tap`, needs no stars.
