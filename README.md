<h1 align="center">
  <br>
  <img src="assets/icon.svg" alt="Notchitup" width="150">
  <br>
  Notchitup
  <br>
</h1>

<p align="center"><b>Music, files, clipboard and notes, right in your MacBook's notch.</b></p>

<p align="center">
  <a href="https://github.com/Arup2003/notchitup/releases/latest"><img src="https://img.shields.io/github/v/release/Arup2003/notchitup?style=flat&color=8b5cff&label=release" alt="Latest release"></a>
  <a href="https://github.com/Arup2003/notchitup/releases"><img src="https://img.shields.io/github/downloads/Arup2003/notchitup/total?style=flat&color=ff5ea8&label=downloads" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-4cc9ff?style=flat" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Apple%20silicon-arm64-555?style=flat" alt="Apple silicon">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-555?style=flat" alt="MIT License"></a>
</p>

<p align="center">
  <img src="assets/hero.svg" alt="The Notchitup shelf open below a MacBook's notch, playing a song" width="100%">
</p>

Say hello to **Notchitup**, which turns the notch on your MacBook into something useful. Move the pointer up to the notch and it opens into a glass shelf: control the song that's playing, keep files close at hand, paste something you copied earlier or jot down a quick note. Move away and it slips back into the notch.

Notchitup lives quietly in your menu bar, with no Dock icon and no windows to manage.

---

## ✨ Features

| | |
|---|---|
| 🎧 **Now playing** | Artwork, play/pause, skip and a progress bar you can drag, for whatever is playing on your Mac. Animated bars appear in the closed notch while music plays. |
| 🏠 **Home** | A greeting and the time, which change through the day. |
| 📂 **File shelf** | Drop files onto the notch to hold them, then drag them out wherever you need them. Nothing is copied or moved. |
| 📋 **Clipboard history** | Your last 20 copies (text, images and files), with formatting kept. Click one to paste it straight into the app you're using. |
| 📝 **Quick notes** | A scratchpad that's always one hover away. |

### 🔒 Private by design

- Clipboard history and notes are **kept in memory only**. They're never saved to disk and are gone when you quit.
- Copies that password managers mark as secret are **never recorded**.
- No Input Monitoring permission, no network access, no analytics.

---

## 📦 Installation

**Requirements**
- macOS **14 Sonoma** or later
- A Mac with **Apple silicon** (M1 or later)
- A MacBook with a notch works best. On other Macs the shelf sits at the top centre of the main display.

### Download

<a href="https://github.com/Arup2003/notchitup/releases/latest/download/Notchitup.dmg"><img src="assets/download.svg" alt="Download Notchitup for macOS" width="230"></a>

Open `Notchitup.dmg` and drag **Notchitup** into the **Applications** folder.

Older unsigned downloads may trigger a verification warning. If macOS cannot verify the app, check for a newer signed and notarized release.

### One-click paste (optional)

To paste a clipboard item with one click, Notchitup needs to press ⌘V for you. Open the clipboard tab and follow the prompt, or turn on Notchitup in **System Settings → Privacy & Security → Accessibility**. Without it, clicking an item copies it so you can paste it yourself.

---

## 🚀 Usage

| To | Do this |
|---|---|
| Open the shelf | Move the pointer to the notch |
| Close it | Move the pointer away, or press **Esc** |
| Switch tabs | Click the icons beside the notch |
| Hold files | Drag files onto the notch |
| Paste from history | Open the clipboard tab and click an item |
| Customize the greeting | Click the laptop icon in the menu bar → **Greeting Name…**. Leave it blank to omit the name. |
| Quit | Click the laptop icon in the menu bar → **Quit Notchitup** |

---

## 📋 Roadmap

- [x] Now playing with artwork and controls 🎧
- [x] File shelf 📂
- [x] Clipboard history with one-click paste 📋
- [x] Quick notes 📝
- [ ] Settings window ⚙️
- [ ] Launch at login 🔁
- [ ] Notes that are kept between launches 💾
- [ ] Intel Mac support 💻

---

## 🛠️ Building from source

You'll need Xcode 16 or later (or its Command Line Tools).

```bash
git clone https://github.com/Arup2003/notchitup.git
cd notchitup
make run
```

| Command | What it does |
|---|---|
| `make app` | Builds `Notchitup.app` (debug) |
| `make run` | Builds and opens the app |
| `make zip` | Local test build, zipped to `.build/Notchitup-local.zip` |
| `make local-dmg` | Local testing only, creates `.build/Notchitup-local.dmg` with an ad hoc signature on the app |
| `make dmg` | Signs and notarizes the app and disk image, producing `.build/Notchitup.dmg` and a ZIP of the stapled app |
| `make release` | Builds both, pushes and publishes a GitHub release (maintainers) |

### Publishing a release

Install a Developer ID Application certificate with its private key. Save Apple notarization credentials in Keychain using the interactive prompt, then set the environment variables below with your certificate name and profile.

```bash
xcrun notarytool store-credentials Notchitup
export NOTARY_PROFILE=Notchitup
export SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
```

Run `make dmg` to test signing, notarization and Gatekeeper checks without publishing. Standalone `make zip` and `make local-dmg` are for local testing only.

1. Raise `CFBundleShortVersionString` (and `CFBundleVersion`) in `Info.plist` and commit.
2. Optionally write release notes to `.build/release-notes.md`; otherwise they're generated from commits.
3. Run `make release`. It needs the [GitHub CLI](https://cli.github.com) signed in with write access.

The download button always points to the latest release, so the README doesn't need updating.

---

## 🧩 How it works

Notchitup is a SwiftUI and AppKit app built with Swift Package Manager. Now-playing information comes from [MediaRemoteAdapter](https://github.com/ungive/mediaremote-adapter), bundled in `Vendor/`, which reads the system's private MediaRemote interface. Because that interface is undocumented, a future macOS update could interrupt the music features until the adapter catches up.

```
notchitup/
├── Sources/Notchitup/   App code
├── Vendor/              MediaRemoteAdapter (BSD 3-Clause)
├── assets/              Icon and README artwork
├── Info.plist           App metadata
└── Makefile             Build, package and release
```

## 🤝 Contributing

Bug reports and ideas are welcome in [Issues](https://github.com/Arup2003/notchitup/issues). To contribute code, fork the repo, make your change on a branch and open a pull request.

## 🙏 Acknowledgements

- [MediaRemoteAdapter](https://github.com/ungive/mediaremote-adapter) by Jonas van den Berg and contributors, for now-playing access on modern macOS.

## 📄 License

Notchitup is released under the [MIT License](LICENSE). The bundled MediaRemoteAdapter keeps its own BSD 3-Clause License.
