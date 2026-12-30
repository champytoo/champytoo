# Releasing

How to make the packages that players download, and what is needed to offer them. The user decides about each
publication: nothing here publishes anything by itself.

## The packages

| System | File, after `ChampyToo-0.9.0-` | Size | Made with |
|---|---|---|---|
| Mac, from macOS 11, Apple and Intel | `macos.dmg` | 7.7 MB | `sh tools/packages/macos.sh`, on a Mac |
| Linux, x86-64 | `linux-x86_64.AppImage` | 5.1 MB | `sh tools/packages/linux.sh amd64` |
| Linux, ARM64 | `linux-aarch64.AppImage` | 5.1 MB | `sh tools/packages/linux.sh arm64` |
| Windows 10 or later, x86-64 | `windows.zip` | 4.3 MB | `sh tools/packages/windows.sh` |
| Android 8 or later, ARM64 | `android.apk` | 12 MB | `sh tools/packages/android.sh` |

The last four need Docker, on any computer. The packages come to `work/release/`. Each has one program with everything
in it, SDL too, and the licenses of all parts. `tools/packages/look_through.sh` stops the work if a package has a file
of the original's kinds, or a path of the computer that it was made on.

- **Linux** needs a C library from 2020 (glibc 2.31). The program looks for Wayland or X11 and for PipeWire, PulseAudio
  or ALSA when it starts. An AppImage is one file that runs without being installed, also on a Steam Deck. A `.deb` or
  `.rpm` would only be for some systems, and a `.tar.gz` leaves the player with a folder and no icon.
- **Windows** gets a `.zip`, as an installer would add nothing but another warning.
- **Android** gets one `.apk` for devices with buttons, such as the handhelds of Retroid. Google's tools only run on
  Intel processors, so on a Mac of today the build takes about five minutes. Whoever builds it accepts
  [Google's terms](https://developer.android.com/studio/terms) for them.
- SDL, Nim, the compiler for Windows and Google's tools have a fixed version and a checksum, in `build_sdl.sh`,
  `tools/setup.sh`, `windows.Dockerfile` and `android.Dockerfile`.
- The containers always begin with the same Debian, and take its packages from an archive as they were on one day. To
  move to a newer one, change the checksum of the image and the day together, in the three files `*.Dockerfile`.

`sh tools/packages/try.sh PACKAGE` starts a finished one for ten seconds, without a window, and says whether it runs. It
takes the package of the system that it runs on, but none for Android.

## A release, step by step

1. Raise the version in `champytoo.nimble`. Put the same version, with today's date and the address of its page, into
   `<releases>` of `tools/packages/io.github.champytoo.champytoo.metainfo.xml`.
2. Write what is new for players into [CHANGES.md](CHANGES.md), and what nobody has tried. `git log v0.9.0..` lists all
   changes since a version. `python3 tools/packages/notes.py 0.9.0` shows what will be on the page of the release.
3. Keep a saved game of this version for the tests of later ones: `tools/bin/nim c -r tests/keep_saves.nim 0.9`, with
   the version. Then let `tests/toldersaves.nim` open it too. It has made-up clubs and people.
4. Run `sh tools/check.sh` with a copy of the original, commit and push.
5. Try the packages first: on GitHub under Actions, "Release", "Run workflow". This makes all of them, runs the tests
   that need no original on each system, and starts each package. It publishes nothing. The packages are at the bottom
   of the page of that run, for three days.
6. Set the tag and push it: `git tag v0.9.0 && git push origin v0.9.0`. `.github/workflows/release.yml` does the same
   again. If all went well, it puts the packages on a **draft** of a release, with their checksums and what CHANGES.md
   says. Only you see the draft.
7. Download the packages from the draft and play with each one that you can. The workflow only sees that a program
   starts, and not what it shows or how it sounds. It does not start the one for Android.
8. Press "Publish release".

If something fails after the tag is there, repair it, and use the next version. A tag that others may have seen should
not move.

While the repository is private, a minute costs $0.062 on a Mac and $0.006 on Linux
([prices](https://docs.github.com/en/billing/reference/actions-runner-pricing)). Each run of the workflow for releases
should cost about $1.50 of the $12 that GitHub gives a free account each month, and the check of a push to `main` less
than $0.10. In a public repository both cost nothing. They have not run yet, so these are estimates.

## When the repository becomes public

Some things are settings on GitHub, and only its owner can change them:

- **Settings, Advanced Security, "Private vulnerability reporting": press "Enable".** [SECURITY.md](SECURITY.md) sends
  people there. GitHub only offers it for public repositories.
- **Settings, Actions, General:** let GitHub ask you before it runs the checks for somebody who has never contributed.
- `.github/workflows/check.yml` then checks each push and each pull request on a Mac too, without a change to it.

## What players see, and what signing would change

**Mac.** The app is signed "ad hoc", so nobody vouches for it. macOS refuses to open it after a download. The player
has to open System Settings, Privacy & Security, press "Open Anyway" and type their password
([Apple](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unknown-developer-mh40616/mac)). To avoid that:

1. Join the [Apple Developer Program](https://developer.apple.com/programs/enroll/), 99 USD a year. For a person it
   asks for the legal name, and players can see that name in the signature.
2. Create a certificate "Developer ID Application", and run `SIGN_AS="Developer ID Application: ..." sh
   tools/packages/macos.sh`. This uses the certificate and turns on what Apple asks for. It has not been tried.
3. Have Apple check the image: `xcrun notarytool submit FILE.dmg --keychain-profile NAME --wait`, then
   `xcrun stapler staple FILE.dmg`. For GitHub, the certificate and a password have to become secrets of the repository.

**Windows.** SmartScreen says "Windows protected your PC". The player presses "More info" and "Run anyway".
[Microsoft's list](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options) says that a
signature does not end this at once: a program has to be downloaded often first. Microsoft's own service costs about
$10 a month, but takes persons only from the USA and Canada. A certificate from others costs $150 to $300 a year.
[SignPath](https://signpath.org/terms.html) signs free software for nothing, in its own name, once a project is known.
The Microsoft Store signs packages itself, but its rules were not looked at.

**Linux.** No warnings, but the player has to allow the file to run as a program.

**Android.** The player has to allow the program that opens the file, such as the browser, to install others. Every
package needs a signature, but anybody can make the key. `android.sh` makes one for tests in `work/android-key`. A
player can only install a new version over the old one if both have the same key. So releases need one of their own,
which must never be lost or published. The user has not made it yet. Until then the workflow for releases says that it
has no key, and leaves out the package for Android. This makes a key, and gives it to the workflow:

```sh
ANDROID_KEY=~/champytoo-android-key sh tools/packages/android.sh     # makes the key first, and then a package with it
base64 -i ~/champytoo-android-key/key | gh secret set ANDROID_KEY
gh secret set ANDROID_KEY_PASSWORD < ~/champytoo-android-key/password
```

The folder has the key and its password. Keep a copy of it where it is safe, such as in a program for passwords. GitHub
keeps both as secrets of the repository: nobody can read them there again, not even you, but whoever may push to the
repository can use them.

Google wants to know who makes a program, also outside of its store. It began on 30 September 2026 in Brazil,
Indonesia, Singapore and Thailand, and other countries follow from 2027. This is only for devices that Google has
certified. The user would have to [register](https://developer.android.com/developer-verification).

## When a player reports an error

The player sends a file such as `problem-20261230-111503.zip`, with a report and usually their autosave. The report
looks like this:

```
ChampyToo 0.9.0, 1d26041
2026-12-30 11:15:03, after 754 seconds
System: macOS 26.6.2, arm64
Window: 1920x1440, gpu, metal, Apple M2
Page: Arsenal/Squad
Day in the game: 9.8.97
SIGSEGV at 0x50724, called from 0x50B9C 0x38F68 libsystem_pthread.dylib+0x6C58
```

- **The first line** has the version, and the commit that the program was made from. With `changed` there was more in it
  than that commit.
- **The last line** says what happened. `SIGSEGV` and `SIGBUS` are a wrong access to memory or a full stack. In the
  second case the same few numbers come again and again. `SIGABRT` is a library that gave up, or no memory left. Windows
  has numbers for these: `0xC0000005` for memory, and `0xC00000FD` for the stack. An exception has its message in the
  line above. `Still computing after 80 seconds` means that the player closed a game that did not answer.
- **The numbers** are places in the program. Take the program of the same version and system out of its package, and ask
  for the names:

  ```sh
  python3 tools/read_report.py problem-20261230-111503.zip ChampyToo.app/Contents/MacOS/ChampyToo
  ```

  The program for Windows is `ChampyToo.exe` in its `.zip`, and that for Android is `lib/arm64-v8a/libchampytoo.so` in
  the `.apk`. For Linux, `./ChampyToo-....AppImage --appimage-extract` writes `squashfs-root/usr/bin/champytoo`. After
  an exception the first three or four names belong to the report itself. The compiler puts small routines into larger
  ones, so a name can be that of the routine around the one that failed.

To see what the player saw, add the name of a new file to that command. The autosave becomes a saved game there. Call it
`game-1.save`, put it into a folder `port` of saved games, and choose it in `Restore Game`. Set aside a game of your own
that is there before.

## Flathub

Parked until the project has more players, as is signing for Macs. Three of
[its requirements](https://docs.flathub.org/docs/for-app-authors/requirements) also speak against it for now (read on
28 December 2026):

- **Its rules on AI.** The manifest, which is the recipe for the package, "must not contain AI-generated or AI-assisted
  content". So there is none in this repository, and an AI must not write one or open the request. A person has to do
  both, without the help of an AI for the text. The use of AI in the program itself, in its documents and in
  `tools/packages/` has to be disclosed, with how much it is. Reviewers may refuse a program because of that.
- **History.** Programs "that have only existed for a very short period of time will generally not be accepted".
  Flathub asks for releases, for real use, and for a promise to look after it.
- **The repository has to be public.**

No technical reason was found that rules it out. A trial package was built from source without network, and it started
on ARM64. What the trial showed, for whoever writes the manifest:

- The runtime `org.freedesktop.Platform` 26.08 has SDL 3.4, so SDL need not be built. Nim can be built from
  `nim-2.4.5.tar.xz` of the release that `tools/setup.sh` names. The commits of the libraries are there too.
- `tools/packages/install_linux.sh` puts the program, the `.desktop` file, the metainfo and the icon in place. The
  licenses have to be added.
- The id `io.github.champytoo.champytoo` fits the address of the repository. An administrator of the organization on
  GitHub can [verify](https://docs.flathub.org/docs/for-app-authors/verification) it by logging in.
- The game draws its own pages for folders, so it needs to read the player's home folder. The rules want the dialog of
  the system instead wherever that would do, and allow exceptions case by case. CorsixTH, which needs the files of Theme
  Hospital, may read the home folder (`--filesystem=home:ro`). If reviewers insist, the game has to offer the system's
  dialog: SDL has one (`SDL_ShowOpenFolderDialog`).
- The metainfo still needs screenshots, at an address of a tag or commit. They must not show photos or data of the
  original: use the invented game.
- Names and icons must not violate trademarks. "ChampyToo" and the icon are our own. But the first page of the game says
  "Championship Manager 97-98" in large letters, and a reviewer could object to that.

## Homebrew

**The main repository** is out of reach for now. [It asks](https://docs.brew.sh/Package-Acceptance-Policy) for 225
stars, 90 forks or 90 watchers if the owner proposes a program, and for a public repository that is at least 30 days
old. A Mac app also has to [pass Gatekeeper](https://docs.brew.sh/Acceptable-Casks), so it has to be notarized.

**A repository of our own** (a "tap") has no such rules: `champytoo/homebrew-tap`, public, with
`tools/packages/champytoo.rb` in its folder `Casks`. The version and the checksum have to be changed for each release.
Players would type:

```sh
brew trust --cask champytoo/tap/champytoo     # Homebrew asks for this since version 6
brew install --cask champytoo/tap/champytoo
```

Homebrew marks the app as downloaded, so without notarizing players still have to press "Open Anyway". A tap is worth
the work when the app is notarized. The file was only checked for its syntax, as nothing can be downloaded yet.
