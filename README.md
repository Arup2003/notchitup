# Notchitup

**Turn your MacBook's notch into a shelf for music, files, clipboard history and quick notes.**

Move the pointer up to the notch and it opens into a glass shelf. Move away and it closes back into the notch. Notchitup lives in the menu bar and has no Dock icon or windows.

[![Latest release](https://img.shields.io/github/v/release/Arup2003/notchitup?label=download)](https://github.com/Arup2003/notchitup/releases/latest)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-black)
[![MIT License](https://img.shields.io/badge/license-MIT-black)](LICENSE)

---

## Features

| | |
|---|---|
| **Now playing** | Shows the song from any music app, with artwork, play/pause, skip and a progress bar you can drag. Animated bars appear in the closed notch while music plays. |
| **Home** | A greeting with the current time, which changes with the time of day. |
| **File shelf** | Drop files on the notch to hold them for later, then drag them out wherever you need them. Files are never copied or moved: the shelf only remembers where they are. |
| **Clipboard history** | Your last 20 copies (text, images and files), with formatting kept. Click one to paste it into the app you're using. |
| **Quick notes** | A scratchpad that's always one hover away, with the standard editing shortcuts. |

### Privacy

- Clipboard history and notes are **kept in memory only**. They're never written to disk and are cleared when you quit.
- Copies that password managers mark as secret are **never recorded**.
- Notchitup works out where the pointer is without the Input Monitoring permission.

---

## Download

**[Download the latest release →](https://github.com/Arup2003/notchitup/releases/latest)**

| Version | Date | Download |
|---|---|---|
| 0.1.0 | 21 December 2026 | [Notchitup-0.1.0.zip](https://github.com/Arup2003/notchitup/releases/download/v0.1.0/Notchitup-0.1.0.zip) |

### Requirements

- A Mac with Apple silicon (M1 or later)
- macOS 14 Sonoma or later
- A MacBook with a notch. On other Macs the shelf appears at the top centre of the main display.

### Install

1. Download the zip and double-click it to unzip it.
2. Move **Notchitup.app** to your **Applications** folder.
3. Right-click **Notchitup.app** and choose **Open**, then click **Open** again.

> **Why step 3?** Notchitup isn't signed with an Apple developer certificate yet, so the first time you open it macOS says it can't check the app for malware. You only need to right-click it once. If macOS still won't open it, go to **System Settings → Privacy & Security** and click **Open Anyway**.

### One-click paste (optional)

To paste a clipboard history item with one click, Notchitup needs to press ⌘V for you. Open the clipboard tab and follow the prompt, or turn on Notchitup under **System Settings → Privacy & Security → Accessibility**. Without it, clicking an item copies it so you can paste it yourself.

---

## Usage

| Action | How |
|---|---|
| Open the shelf | Move the pointer to the notch |
| Close the shelf | Move the pointer away, or press **Esc** |
| Switch tabs | Click the icons beside the notch |
| Hold files | Drag files onto the notch |
| Paste from history | Open the clipboard tab and click an item |
| Quit | Click the laptop icon in the menu bar and choose **Quit Notchitup** |

---

## Building from source

You'll need Xcode 16 or later, or its Command Line Tools.

```sh
git clone https://github.com/Arup2003/notchitup.git
cd notchitup
make run
```

| Command | What it does |
|---|---|
| `make app` | Builds `Notchitup.app` (debug build) |
| `make run` | Builds and opens the app |
| `make zip` | Builds an optimized app and zips it to `.build/Notchitup-<version>.zip` |
| `make release` | Builds the zip, pushes and publishes a GitHub release (maintainers only) |

### Publishing a release

1. Raise `CFBundleShortVersionString` in `Info.plist` (for example `0.1.0` → `0.2.0`).
2. Add the new version to the **Download** table above and commit both changes.
3. Run `make release`. This needs the [GitHub CLI](https://cli.github.com) signed in with write access to the repo.

---

## How it works

Notchitup is a SwiftUI and AppKit app built with Swift Package Manager. Now-playing information comes from [MediaRemoteAdapter](https://github.com/ungive/mediaremote-adapter), which is included in `Vendor/` and reads the system's private MediaRemote interface. Because that interface is undocumented, a future macOS update could break the music features until the adapter is updated.

## Acknowledgements

- [MediaRemoteAdapter](https://github.com/ungive/mediaremote-adapter) by Jonas van den Berg and contributors, used under the BSD 3-Clause License. See `Vendor/MediaRemoteAdapter/LICENSE`.

## License

Notchitup is released under the [MIT License](LICENSE). The bundled MediaRemoteAdapter keeps its own BSD 3-Clause License.
