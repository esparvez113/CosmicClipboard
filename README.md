# 🪐 Cosmic Clipboard for macOS

A native, high-performance clipboard manager, screenshot editor, color picker, text extractor (OCR), and screen recorder for macOS (Apple Silicon, macOS 14+), crafted in **Swift & SwiftUI**.

---

## ⬇️ Download

Download the latest macOS installer (`CosmicClipboard.dmg`) directly from the [Releases](https://github.com/esparvez113/CosmicClipboard/releases/latest) page:

👉 **[Download CosmicClipboard.dmg](https://github.com/esparvez113/CosmicClipboard/releases/latest/download/CosmicClipboard.dmg)**

### Installation
1. Open the downloaded **`CosmicClipboard.dmg`**.
2. Drag **Cosmic Clipboard.app** into your **Applications** folder.
3. Launch **Cosmic Clipboard** from Applications.
   *(If macOS Gatekeeper warns on first launch because the app is ad-hoc signed, right-click the app in Applications → **Open**, or run `xattr -cr /Applications/CosmicClipboard.app`.)*

---

## ✨ Features

- **Omni-Clipboard Monitoring & History**:
  - Automatically records copied text, headings, links/URLs, tables/spreadsheets, documents (PDF/text), colors, and images.
  - Custom Collections & Destinations (**All clips**, **Pinned**, **Recently copied**) with instant search and filtering.
  - Floating window pinning and Smart Minimize auto-docking.
  - Privacy protection: automatically ignores concealed or transient copies from **1Password**, **Bitwarden**, and **Apple Keychain**.
- **Screenshot Capture & Annotation (`⌘ + ⇧ + 0`)**:
  - Region selection or full-screen (`Space`) capture with live dimensions.
  - Built-in editor with arrows, shapes (rectangle, circle, triangle), freehand pencil, text overlays, undo (`⌘ + Z`), pin-to-screen, save, and one-click copy.
  - Automatic QR code & link detection.
- **Screen Color Picker**:
  - Dedicated title bar color picker with magnified pixel loupe (`7×7` grid) and `#HEX` readout.
  - Left-click any pixel to copy `#HEX` to clipboard and close immediately, or use the eyedropper inside screenshot edit mode.
- **Text Extractor / OCR (`⌘ + ⇧ + T`)**:
  - Windows 11 Text Extractor-style drag-to-copy workflow powered by Apple Vision OCR.
  - Drag over any text on screen (images, videos, PDFs, UI dialogs) to extract and copy directly to clipboard.
- **Screen Recorder (`⌘ + ⇧ + 9`)**:
  - Record full screen (with monitor selection), custom region on any display, or a specific running application window.
  - Supports up to **2K / 4K** resolution and **90fps / 120fps**, with optional microphone audio capture and notch/dock-aware floating control bar.
- **Customizable Global Shortcuts**:
  - Configure shortcuts for Clipboard Popup, Screenshot Tool, Screen Recorder, and Text Extractor in Preferences.

---

## 🛠️ Building from Source

Requires macOS 14.0+ on Apple Silicon (`arm64`) and Xcode Command Line Tools (`swiftc`).

```bash
git clone https://github.com/esparvez113/CosmicClipboard.git
cd CosmicClipboard

# Build and run CosmicClipboard.app
./scripts/build.sh --run

# Optional: Package into a DMG (uses create-dmg if installed, or hdiutil fallback)
./scripts/create_dmg.sh
```

---

## 📁 Project Structure

```text
CosmicClipboard/
├── Package.swift
├── Resources/
│   ├── Info.plist
│   ├── AppIcon.icns
│   └── Assets/
├── Sources/
│   ├── App/        # App entry point, menu bar status item, borderless window management
│   ├── Core/       # Clipboard monitor, store, hotkeys, screen capture, recorder, OCR
│   ├── Models/     # Clipboard items, collections, settings, keyboard shortcuts
│   └── UI/         # Theme tokens, cards, overlays, toolbar, settings views
└── scripts/
    ├── build.sh
    └── create_dmg.sh
```
