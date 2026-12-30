# Releasing

How to make the packages that players download, and what is needed to offer them. The user decides about each
publication: nothing here publishes anything by itself.

## The packages

| System | File, after `ChampyToo-0.9.0-` | Size | Made with |
|---|---|---|---|
| Mac, from macOS 11, Apple and Intel | `macos.dmg` | 6.3 MB | `sh tools/packages/macos.sh`, on a Mac |
| Linux, x86-64 | `linux-x86_64.AppImage` | 4.4 MB | `sh tools/packages/linux.sh amd64` |
| Linux, ARM64 | `linux-aarch64.AppImage` | 4.4 MB | `sh tools/packages/linux.sh arm64` |
| Windows 10 or later, x86-64 | `windows.zip` | 3.5 MB | `sh tools/packages/windows.sh` |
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

## A release, step by step

1. Raise the version in `champytoo.nimble`. Put the same version with today's date into `<releases>` of
   `tools/packages/io.github.champytoo.champytoo.metainfo.xml`.
2. Run `sh tools/check.sh` with a copy of the original, commit and push.
3. If you like, try the packages first: on GitHub under Actions, "Release", "Run workflow". This only makes them.
4. Set the tag and push it: `git tag v0.9.0 && git push origin v0.9.0`. `.github/workflows/release.yml` then makes all
   packages and puts them on a **draft** of a release, with their checksums. Only you see the draft.
5. Download the packages from the draft and start each one that you can. Write what is new.
6. Press "Publish release".

While the repository is private, a minute costs $0.062 on a Mac and $0.006 on Linux
([prices](https://docs.github.com/en/billing/reference/actions-runner-pricing)). A release should cost about $1 of
the $12 that GitHub gives a free account each month. In a public repository it costs nothing. The workflow has not run
yet, so this is an estimate.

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
which must never be lost or published: name its folder with `ANDROID_KEY`. The user has not decided about it yet, and
the workflow for releases makes no package for Android until then.

Google wants to know who makes a program, also outside of its store. It began on 30 September 2026 in Brazil,
Indonesia, Singapore and Thailand, and other countries follow from 2027. This is only for devices that Google has
certified. The user would have to [register](https://developer.android.com/developer-verification).

## When a player reports an error

`problem.txt` has a line such as `IndexDefect at 0x5B20 0x10C8 ...`. These are places in the program of that release.
Take the program out of the package, and ask for the names of the routines:

```sh
atos -o ChampyToo.app/Contents/MacOS/ChampyToo -arch arm64 --offset 0x5B20 0x10C8   # x86_64 for an Intel Mac
llvm-symbolizer --relative-address --obj=ChampyToo.exe 0x5B20 0x10C8                # Windows
eu-addr2line -f -e squashfs-root/usr/bin/champytoo 0x5B20 0x10C8                    # Linux
eu-addr2line -f -e lib/arm64-v8a/libchampytoo.so 0x5B20 0x10C8                      # Android
```

The first three names belong to the report itself. `./ChampyToo-....AppImage --appimage-extract` writes
`squashfs-root`.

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
