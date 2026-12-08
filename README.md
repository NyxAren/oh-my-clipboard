<p align="center">
  <img src="assets/logo.png" width="128" height="128" alt="oh-my-clipboard icon">
</p>

<h1 align="center">oh-my-clipboard</h1>

<p align="center">
  A lightweight, free and open-source clipboard manager for macOS.<br>
  <b>English</b> · <a href="readme/README.zh-TW.md">繁體中文</a> · <a href="readme/README.zh-CN.md">简体中文</a> · <a href="readme/README.ja.md">日本語</a> · <a href="readme/README.ko.md">한국어</a> · <a href="readme/README.es.md">Español</a> · <a href="readme/README.fr.md">Français</a> · <a href="readme/README.de.md">Deutsch</a>
</p>

---

Press ⇧⌘V to bring up a shelf of everything you've copied, then pick a card to paste it back into the app you were using. Your history stays on your Mac.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/shots/shelf-en-dark.jpg">
    <img src="docs/shots/shelf-en-light.jpg" width="860" alt="The shelf of cards at the bottom of the screen">
  </picture>
</p>

[Website](https://omc.nyxaren.io/)

## Less is more

oh-my-clipboard does one thing: it remembers what you copy and lets you paste it again. It has just enough features to be useful every day, and nothing you'll never touch.

- **Free and open source**: no accounts, no subscription, no ads
- **Tiny**: a download of about 3 MB, built with Apple's own frameworks; the only third-party component is Sparkle, which handles updates
- **Private**: no cloud sync, no analytics; your history never leaves your Mac

## Features

- **Shelf of cards** at the bottom of the screen, color-coded by the app you copied from
- **Your own shortcut**: ⇧⌘V by default; record any other combination in Settings
- **Paste back** with ↩, as plain text with ⇧↩, or the first nine cards with ⌘1–⌘9
- **Search** as you type, with filters such as `app:safari`, `type:image` (`text`, `rich`, `link`, `image`, `file`) and `date:today` (`yesterday`, `7d`, `30d`, `2026-05`)
- **Quick Look style preview** with Space; copy without pasting with ⌘C; delete with ⌫ and undo with ⌘Z
- **Privacy first**: skips password managers and content marked as concealed, lets you exclude any app, and removes entries automatically after a retention period you choose
- **Sounds** when a copy succeeds and when you paste from the shelf (can be turned off)
- **Automatic updates**: shows what’s new, then downloads and installs with one click; optionally includes pre-releases
- **Eight languages**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français and Deutsch. It follows your Mac's language by default; pick another in **Settings › General › Language** (the same setting as **System Settings › General › Language & Region › Applications**)

## Requirements

- macOS 26 or later
- To build from source: Command Line Tools (`xcode-select --install`); the full Xcode is not needed

## Install

Pick **one** way per Mac (see [Don't mix install methods](#dont-mix-install-methods)).

### A. Download a release

1. Download the latest `.dmg` from [Releases](https://github.com/NyxAren/oh-my-clipboard/releases) and drag oh-my-clipboard into Applications.
2. The app is not notarized by Apple yet, so Gatekeeper blocks it the first time. Open **System Settings › Privacy & Security**, scroll down and click **Open Anyway**.

### B. Build from source

```zsh
scripts/make-cert.sh   # create a local code-signing certificate (once per Mac)
scripts/bundle.sh      # build, install to ~/Applications and launch; run again after pulling changes
```

### After installing

Turn on oh-my-clipboard in **System Settings › Privacy & Security › Accessibility**. Without it, choosing a card can't paste into the app you were using.

## Updates

Once a day the app checks for a newer version. When it finds one, a window shows what’s new; click **Install Update** and the app downloads the update, replaces itself, and relaunches. Your history and settings are kept. You can also choose **Check for Updates…** in the menu bar menu at any time.

To try pre-release versions, turn on **Include pre-releases** in **Settings › About**.

Updates are delivered with [Sparkle](https://sparkle-project.org), and each one is checked against a signature before it’s installed. The check downloads the update list from `nyxaren.github.io` and the update itself from GitHub, and sends nothing but the app name and version. No clipboard content or personal data leaves your Mac. You can turn off **Check for updates automatically** in the same place.

## Don't mix install methods

- Accessibility permission is tied to the app's **signing certificate**, not its name. Release builds and your own builds are signed with different certificates.
- If you switch from a release to your own build (or the other way around), macOS treats it as a different app: the switch in Accessibility may still look on, but pasting won't work.
- `bundle.sh` installs to `~/Applications`, while the `.dmg` goes to `/Applications`. If both exist, the older copy may be the one that starts at login.
- If you do switch: **remove** oh-my-clipboard from Accessibility, add it again, and delete the app in the other location.

## Move your history and settings to another Mac

1. Quit oh-my-clipboard from the menu bar on both Macs.
2. History: copy the whole `~/Library/Application Support/OhMyClipboard/` folder (`clips.sqlite`, `clips.sqlite-wal` and `clips.sqlite-shm` must move together).
3. Settings:

   ```zsh
   defaults export com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # on the old Mac
   defaults import com.ohmyclipboard.OhMyClipboard ~/Desktop/omc.plist   # on the new Mac
   ```

Your history may contain passwords. Transfer it with AirDrop or a USB drive rather than cloud storage, and delete the intermediate files afterwards.

## Contributing

Bug reports and ideas are welcome in [Issues](https://github.com/NyxAren/oh-my-clipboard/issues). Before opening a pull request:

- For anything bigger than a small fix, open an issue first so we can agree on the approach.
- Add or update tests for the behavior you change, and make sure `scripts/test.sh` passes.
- Keep each pull request to one change, and describe what it does and how you checked it.
- For UI changes, include before and after screenshots in both light and dark mode (`scripts/shelf-snapshot.sh` renders them in every supported language).
- Translations other than English and Traditional Chinese, in the app and in the READMEs, were machine-generated. If you're a native speaker and something reads oddly, corrections are very welcome.

## Development

```zsh
scripts/test.sh                        # unit tests (add --filter <name> to run some)
scripts/e2e-capture.sh                 # end-to-end test using a private pasteboard and a temporary database
scripts/shelf-snapshot.sh <out-dir>    # render the shelf and Settings window with sample data, in every supported language
```

Interface text is written in English in the code; translations live in `Sources/ClipMac/Resources/<language>.lproj/`. When you add or change a string, update `Localizable.strings` in every language folder too; the tests check that every string is translated into every language. If you can't translate one, open the pull request anyway and say so, and we'll fill it in.

When the app binary is run with `--watch-pasteboard`, it refuses to start unless you also pass a temporary `--db`, so tests never write to your real history.

## License

[MIT](LICENSE). Updates use [Sparkle](https://sparkle-project.org), also MIT licensed.
