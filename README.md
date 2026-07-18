# SpeedReaderNotch

Speed-read your Apple Books library in your MacBook's notch. One word at a
time (RSVP, Spritz-style) with a fixed-anchor highlighted letter, so your
eyes never move.

- **Click the notch bar** to play/pause; **hover** to reveal speed, progress,
  and rewind controls (`⟲10` jumps back ten words).
- Reads DRM-free epubs straight from your Apple Books library — no export
  step. *Books Store purchases are DRM-protected and can't be read.*
- Remembers your position and speed per book.
- Works on Macs without a notch too (draws its own bar).

## Status

Early skeleton. The RSVP engine, notch bar UI, and settings system are in
place with demo text; epub parsing and the library picker are next.

## Building

Requires macOS 14+ and the Swift 6 toolchain (Xcode or Command Line Tools).

```sh
swift run           # build & launch
swift test          # run unit tests
```

## Architecture

Systems are deliberately decoupled so each can change independently:

| Directory | Role |
|---|---|
| `Sources/.../Configuration` | `AppSettings` — every tunable (colors, WPM, notch size, pacing) lives here, persists to UserDefaults, and publishes changes so the UI updates live. `Theme` resolves raw values into SwiftUI types. |
| `Sources/.../RSVP` | Pure-logic reading engine: `Tokenizer`, `ORP` (anchor-letter math), `PacingStrategy` (swappable timing algorithms), `RSVPEngine` (play/pause/rewind state machine). Fully unit-tested, no UI imports. |
| `Sources/.../NotchUI` | `NotchGeometry` (screen/notch math), `NotchPanelController` (borderless always-on-top panel), SwiftUI views for the bar, word display, and hover controls. |
| `Sources/.../Library` | `LibraryScanner` (finds books, detects DRM), `TextSource` protocol + `EPUBParser` (more formats can be added without touching the engine). |
| `Sources/.../Persistence` | `ProgressStore` — per-book reading position as JSON in Application Support. |

**To add a tunable:** add a default + key + published property in
`AppSettings.swift`, then read it where needed. Nothing else to wire up.

## License

MIT
