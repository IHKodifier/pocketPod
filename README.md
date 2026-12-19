<div align="center">

<img src="assets/branding/pocketpod_icon.png" alt="PocketPod App Icon" width="116" />

# PocketPod

### Classic iOS iPod simplicity, reimagined for Android in 2026.

A **100% local-first, offline Hi-Res music player** engineered with Flutter, Riverpod, SQLite, and Android's native hardware DSP — zero accounts, zero cloud lock-in, zero telemetry, zero streaming bloat.

<p>
  <a href="https://github.com/IHKodifier/pocketPod/releases"><img src="https://img.shields.io/badge/version-1.3.0-058CF5?style=for-the-badge" alt="Version 1.3.0" /></a>
  <img src="https://img.shields.io/badge/platform-Android%207.0%2B%20(API%2024%2B)-1C1D22?style=for-the-badge&logo=android&logoColor=3DDC84" alt="Android 7.0+" />
  <img src="https://img.shields.io/badge/Flutter-Dart%203.12-015DE6?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter & Dart 3.12" />
  <img src="https://img.shields.io/badge/Audio-FLAC%20%7C%20ALAC%20%7C%2024--Bit-0B132B?style=for-the-badge" alt="Hi-Res Local Audio" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPLv3-058CF5?style=for-the-badge" alt="GNU GPL v3.0" /></a>
</p>

<p>
  <a href="https://github.com/IHKodifier/pocketPod/releases/download/v1.3.0/app-arm64-v8a-release.apk">
    <img src="https://img.shields.io/badge/Download%20APK-v1.3.0%20(arm64--v8a)-015DE6?style=for-the-badge&logo=android&logoColor=white" alt="Download PocketPod v1.3.0 APK" />
  </a>
</p>

<p>
  <a href="#visual-showcase">Visual Showcase</a> &bull;
  <a href="#why-pocketpod">Why PocketPod</a> &bull;
  <a href="#feature-deep-dive">Features</a> &bull;
  <a href="#architecture--engineering">Architecture</a> &bull;
  <a href="#download--install">Download</a> &bull;
  <a href="#getting-started">Build &amp; Run</a> &bull;
  <a href="#license">License</a>
</p>

</div>

---

## Visual Showcase

### Instant Dual-Theme DNA — Daylight & Smoked Charcoal

Crafted around **Classic iPod Clarity meets Modern 2026 Material 3**: subtle ambient mesh lighting, glassmorphic chrome, tabular numerals, and signature **Apple Blue 2026** (`#058CF5` → `#015DE6`) selection gradients — switchable in a single tap from any screen.

<table>
  <tr>
    <td align="center" width="25%">
      <img src="docs/screenshots/now-playing-daylight.png" alt="Now Playing — Daylight Mode" width="210" />
      <br /><sub><b>Now Playing · Daylight</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/now-playing-charcoal.png" alt="Now Playing — Smoked Charcoal Mode" width="210" />
      <br /><sub><b>Now Playing · Charcoal</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/artists-daylight.png" alt="Artists Library — Daylight Mode" width="210" />
      <br /><sub><b>Library · Daylight</b></sub>
    </td>
    <td align="center" width="25%">
      <img src="docs/screenshots/artists-charcoal.png" alt="Artists Library — Smoked Charcoal Mode" width="210" />
      <br /><sub><b>Library · Charcoal</b></sub>
    </td>
  </tr>
</table>

### Built for Collectors, Engineered for Speed

<table>
  <tr>
    <td align="center" width="33.3%">
      <img src="docs/screenshots/albums-charcoal.png" alt="Albums Grid with 24-Bit Hi-Res Badges" width="240" />
      <br /><sub><b>Albums Grid</b><br />2-column artwork cards &amp; 24-BIT hi-res pills</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="docs/screenshots/songs-az-daylight.png" alt="Songs A-Z List with Frosted Alphabet Rail" width="240" />
      <br /><sub><b>Songs A–Z &amp; Index Rail</b><br />Inline filter + tactile frosted A–Z scrubber</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="docs/screenshots/playlists-daylight.png" alt="Playlists, Smart Lists, and M3U8 Imports" width="240" />
      <br /><sub><b>Playlists &amp; Smart Lists</b><br />On-The-Go, Top 25, Recently Added &amp; <code>.m3u8</code></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33.3%">
      <img src="docs/screenshots/up-next-charcoal.png" alt="Up Next Queue with Drag Reorder" width="240" />
      <br /><sub><b>Up Next Queue</b><br />Drag-to-reorder &amp; one-tap Save as Playlist</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="docs/screenshots/watched-folders-daylight.png" alt="Watched Folders for Internal Storage and SD Card" width="240" />
      <br /><sub><b>Watched Folders</b><br />Internal storage, SD Card &amp; USB/MTP drops</sub>
    </td>
    <td align="center" width="33.3%">
      <img src="docs/screenshots/lockscreen-charcoal.png" alt="Android 13+ Lock Screen Media Widget" width="240" />
      <br /><sub><b>Lock Screen Controls</b><br />Android 13+ media widget &amp; custom seek steps</sub>
    </td>
  </tr>
</table>

<details>
<summary><b>Preview: Equalizer Interface (Stitch Design Concept)</b></summary>
<br />
<p align="center">
  <img src="docs/screenshots/equalizer-charcoal.png" alt="PocketPod Equalizer UI Concept" width="250" />
  <br /><sub><i>Stitch visual concept. In production, PocketPod binds directly to Android's native <b>5-band hardware <code>AndroidEqualizer</code> DSP</b> (<code>60Hz</code>, <code>230Hz</code>, <code>910Hz</code>, <code>3.6kHz</code>, <code>14kHz</code>) with 8 Classic iPod presets for authentic hardware-accelerated EQ.</i></sub>
</p>
</details>

---

## Why PocketPod?

Modern music apps buried your personal collection under algorithmic feeds, podcasts, audiobooks, subscriptions, and login walls. **PocketPod brings back the focus of a dedicated pocket music player** — engineered from the ground up for high-resolution local libraries on modern Android hardware.

- **100% Local-First & Private** — No accounts, no internet permissions required for playback, no analytics, and no cloud sync dependencies. Your files stay on your device.
- **Audio-Only Discipline** — Four clean root tabs (**Playlists**, **Artists**, **Songs**, **Albums**) with zero podcasts, video tabs, or social clutter.
- **Tactile Hardware Craft** — Continuous spinning **Vinyl Turntable** artwork, a **Zoom-Lens Scrubber** with a magnified frosted-glass timestamp pill, zero-overhead **Marquee** titles, and configurable **Haptic Feedback** (`Low` / `Mid` / `High`).
- **Audiophile Pipeline** — Lossless & lossy support (`FLAC`, `ALAC`, `WAV`, `MP3`, `M4A`, `AAC`, `OGG`, `OPUS`), gapless transitions, ReplayGain Sound Check normalization, and real Android hardware DSP equalization.

---

## Feature Deep-Dive

### Playback & Audiophile DSP

| Capability | User Experience | Technical Implementation |
| :--- | :--- | :--- |
| **Gapless Local Engine** | Seamless album transitions for live records and concept albums | `just_audio` audio pipeline with unified `AudioSource.file` & bundled demo `AudioSource.asset` queues |
| **5-Band Hardware Equalizer** | Real-time tonal shaping with 8 Classic iPod presets (`Flat`, `Acoustic`, `Bass Booster`, `Electronic`, `Jazz`, `Late Night`, `Rock`, `Vocal Booster`) | Binds directly to Android's hardware `AndroidEqualizer` (`60Hz`, `230Hz`, `910Hz`, `3.6kHz`, `14kHz`, `±15 dB`) inside `AudioPipeline` |
| **Sound Check (ReplayGain)** | Consistent perceived loudness across quiet acoustic tracks and loud masters | Pure-Dart `ReplayGainCalculator` applying $10^{\text{dB}/20}$ linear scaling clamped to `[0.15, 1.0]` unity headroom + `0.3×` audio-focus ducking |
| **Per-Track Position Resume** | Pick up long DJ sets, classical movements, or live albums right where you left off | Persisted in SQLite `tracks.last_position_ms` via 3-second periodic checkpoints with a 2-second end-margin reset guard |
| **OS & Lock Screen Controls** | Full lock-screen media card, notification controls, Bluetooth AVRCP, and headphone disconnect pause | `audio_service` (`BaseAudioHandler` + `QueueHandler` + `SeekHandler`), `audio_session` focus/becoming-noisy listeners, and Android 13+ `PlaybackStateCompat.CustomAction` (`5s` / `10s` / `15s` / `30s` seek intervals) |

### Library, Storage & Metadata

| Capability | User Experience | Technical Implementation |
| :--- | :--- | :--- |
| **Watched Folders & Rescan** | Point PocketPod to Internal Storage, SD Cards, or USB/MTP folders and toggle sources on/off | `LocalLibraryScanner` with `file_picker` + `permission_handler`, incremental indexing across 8 audio extensions, and cached cover-art extraction |
| **Built-In ID3 Tag Editor** | Fix track titles, artists, albums, album artists, track/disc numbers, years, and genres right on device | `TagEditorService` reading/writing container metadata via `audio_metadata_reader` and atomically synchronizing SQLite |
| **Full Playlist CRUD & `.m3u8`** | Create, rename, reorder, and delete playlists — plus auto-import existing `.m3u` / `.m3u8` files from watched folders | Relational `playlists` + `playlist_tracks` tables, custom `M3u8Parser` (`#EXTINF` + relative/absolute path resolution), and built-in **On-The-Go**, **Top 25 Most Played**, and **Recently Added** smart lists |
| **Instant Global Search & A–Z Rail** | Sub-millisecond search across artists, albums, songs, and playlists, plus drag-to-scrub A–Z navigation | Indexed SQLite `COLLATE NOCASE` queries paired with a glassmorphic `PocketPodAlphabetRail` emitting haptic ticks |

### Tactile 2026 UI & Motion

- **Spinning Vinyl Turntable Artwork** (`VinylTurntableArtwork`): Circular album label recessed inside a micro-grooved dark platter with stationary studio sheen; rotates smoothly at 12s/rev while playing, freezes at its exact angle on pause, and isolates GPU repaints inside a `RepaintBoundary`.
- **Zoom-Lens Progress Scrubber** (`ZoomLensScrubber`): Expands from `16 dp` to `26 dp` on drag with an Apple Blue halo and projects a floating frosted-glass **Zoom Lens Timer Pill** clamped above your finger with live tabular timestamps.
- **Zero-Overhead Marquee** (`MarqueeText`): Measures overflow with `TextPainter` against layout constraints — renders a static `Text` with zero scheduled frames when it fits, and smoothly scrolls with a `ShaderMask` edge fade only when truncated.
- **Universal Glassmorphic Mini-Player** (`MiniPlayerBar`): Persistent frosted floating pill (`BackdropFilter` blur) across Library, Detail, and Search views with quick play/pause, skip, and tap-to-expand gestures.
- **Zero-Flicker Theme Hydration**: Pre-loads saved `AppSettings` in `main.dart` before `runApp` so the first frame renders directly in **Daylight**, **Smoked Charcoal**, or **System** mode.

---

## Architecture & Engineering

PocketPod follows a strict **layered, contract-driven architecture** (`UI → Riverpod State → Core Contracts → Local Data Implementations`) with zero third-party cloud SDKs and full dependency injection for deterministic testing.

```mermaid
flowchart TB
    subgraph UI["Presentation Layer (lib/features & lib/core/widgets)"]
        Router["GoRouter StatefulShellRoute\n(Playlists · Artists · Songs · Albums)"]
        Screens["Feature Screens\nNow Playing · Up Next · EQ · Tag Editor · Search · Watched Folders"]
        Theme["Design System Tokens\nDaylight & Smoked Charcoal · Apple Blue 2026"]
    end

    subgraph State["State & DI Layer (lib/core/providers)"]
        Providers["Riverpod ProviderScope\nSettingsController · Reactive Library & Playback Streams"]
    end

    subgraph Contracts["Domain Contracts (lib/core/contracts)"]
        C1["AudioController"]
        C2["LibraryRepository"]
        C3["LibraryScanner"]
        C4["SettingsRepository"]
    end

    subgraph Data["Local Data & Hardware Layer (lib/data)"]
        Audio["JustAudioController + PocketPodAudioHandler\njust_audio · audio_service · audio_session · AndroidEqualizer"]
        DB["SqfliteLibraryRepository + PocketPodDatabase\nSQLite Schema v2 (5 tables · 12 indexes · FK cascade)"]
        Scanner["LocalLibraryScanner + M3u8Parser + TagEditorService\naudio_metadata_reader · file_picker · DemoLibrarySeeder"]
        Prefs["SharedPrefsSettingsRepository\nSharedPreferences"]
    end

    Router --> Screens
    Screens --> Providers
    Theme -.-> Screens
    Providers --> C1 & C2 & C3 & C4
    C1 --> Audio
    C2 --> DB
    C3 --> Scanner
    C4 --> Prefs
    Scanner --> DB
```

### Tech Stack

| Layer | Technology | Purpose |
| :--- | :--- | :--- |
| **Framework** | Flutter · Dart `^3.12.2` | Edge-to-edge Material 3 UI, custom painters, GPU-isolated animations |
| **State & DI** | `flutter_riverpod` (`^2.6.1`) | Reactive providers, controller state, clean test overrides |
| **Navigation** | `go_router` | `StatefulShellRoute.indexedStack` preserving scroll state across 4 root tabs |
| **Audio & DSP** | `just_audio`, `audio_service`, `audio_session` | Gapless playback, Android 5-band `AndroidEqualizer`, OS media session & focus |
| **Persistence** | `sqflite`, `shared_preferences`, `path_provider` | Normalized SQLite v2 library DB (`PRAGMA foreign_keys = ON`) & instant settings |
| **Storage & Tags** | `audio_metadata_reader`, `file_picker`, `permission_handler` | Local filesystem scanning, embedded cover extraction, on-device ID3 tag editing |
| **Typography** | `google_fonts` (`Inter`) | Tabular figures (`FontFeature.tabularFigures()`) across timestamps, indices, & dB meters |
| **Android Release** | Kotlin Gradle DSL + R8 | `minSdk 24`, Java 17 target, `isMinifyEnabled = true`, `isShrinkResources = true` |

### SQLite Local Schema (`v2`)

PocketPod stores your entire music graph in a single local SQLite database (`pocket_pod.db`) with `PRAGMA foreign_keys = ON` and **12 targeted indexes** (`COLLATE NOCASE` for artist/album/title sorting, descending indexes for `play_count` and `date_added_ms`, and partial unique indexing on `file_path`):

- `watched_folders` — Tracked storage roots (`Internal`, `SD Card`, `USB`), enabled toggle, and scan timestamps.
- `tracks` — Full audio metadata, bit-depth/sample-rate/bitrate telemetry, cached artwork paths, `replay_gain_track_db`, `play_count`, and `last_position_ms`.
- `playlists` & `playlist_tracks` — Built-in (`On-The-Go`), custom, and imported `.m3u8` playlists with ordered positions and `ON DELETE CASCADE` integrity.
- `play_history` — Timestamped listening log powering smart lists and playback statistics.

### Repository Layout

```text
pocket_pod/
├── assets/
│   ├── branding/              # Click-wheel app icon & author avatar
│   └── demo_audio/            # Bundled offline WAV demo tracks for instant first-launch playback
├── docs/
│   ├── design/                # DESIGN_SYSTEM.md & SCREENS_SPEC.md (canonical token specs)
│   └── screenshots/           # High-DPI Stitch UI showcase renders (Daylight & Charcoal)
├── lib/
│   ├── core/
│   │   ├── contracts/         # Abstract interfaces (Audio, Library, Scanner, Settings)
│   │   ├── models/            # Immutable value models (Track, Equalizer, AppSettings, etc.)
│   │   ├── providers/         # Riverpod DI & reactive state controllers
│   │   ├── router/            # GoRouter multi-branch shell configuration
│   │   ├── services/          # Native Android platform channel bridge
│   │   ├── theme/             # Daylight & Smoked Charcoal palettes, typography, radii
│   │   └── widgets/           # VinylTurntable, ZoomLensScrubber, MarqueeText, MiniPlayerBar
│   ├── data/
│   │   ├── audio/             # JustAudioController, PocketPodAudioHandler, ReplayGainCalculator
│   │   ├── db/                # PocketPodDatabase (SQLite v2) & SqfliteLibraryRepository
│   │   ├── demo/              # DemoLibrarySeeder
│   │   ├── scanner/           # LocalLibraryScanner, M3u8Parser, TagEditorService
│   │   └── settings/          # SharedPrefsSettingsRepository
│   └── features/              # Library, Player, Playlists, Search, Settings & About screens
└── test/                      # 112 unit & widget tests across 17 suites (sqflite_common_ffi)
```

---

## Download & Install

Grab the latest pre-built Android APK directly from the [**v1.3.0 GitHub Release**](https://github.com/IHKodifier/pocketPod/releases/tag/v1.3.0) — no Play Store account required.

### What's New in v1.3.0
- **Open With from Android File Browsers**: Long-press any MP3, FLAC, M4A, AAC, OGG, OPUS, or WAV file in an Android file manager and choose **PocketPod** to play it immediately (cold or warm launch, `content://` & `file://` URIs).
- **Direct Track Sharing**: Tap the new **Share Track** button on the Now Playing screen (or in the track options sheet) to send the currently playing audio file via Android's native Share Sheet (`FileProvider`, including bundled demo tracks).
- **Lean Split-ABI Release APKs**: Separate `arm64-v8a`, `armeabi-v7a`, and `x86_64` builds for smaller download sizes.

<p align="center">
  <a href="https://github.com/IHKodifier/pocketPod/releases/download/v1.3.0/app-arm64-v8a-release.apk">
    <img src="https://img.shields.io/badge/Download%20APK%20(arm64--v8a)-v1.3.0%20·%2023.2%20MB-058CF5?style=for-the-badge&logo=android&logoColor=white" alt="Download PocketPod v1.3.0 arm64-v8a APK" />
  </a>
</p>

| Build | Architecture | Size | Best For |
| :--- | :--- | :--- | :--- |
| [**`app-arm64-v8a-release.apk`**](https://github.com/IHKodifier/pocketPod/releases/download/v1.3.0/app-arm64-v8a-release.apk) | 64-bit ARM (`arm64-v8a`) | 23.2 MB | **Recommended** — most modern Android phones |
| [**`app-armeabi-v7a-release.apk`**](https://github.com/IHKodifier/pocketPod/releases/download/v1.3.0/app-armeabi-v7a-release.apk) | 32-bit ARM (`armeabi-v7a`) | 21.0 MB | Older 32-bit Android devices |
| [**`app-x86_64-release.apk`**](https://github.com/IHKodifier/pocketPod/releases/download/v1.3.0/app-x86_64-release.apk) | 64-bit x86 (`x86_64`) | 24.7 MB | Android emulators & x86_64 devices |

1. Tap the matching `.apk` above (R8-shrunk release build, Android 7.0+ / API 24+) — or browse [all releases](https://github.com/IHKodifier/pocketPod/releases).
2. On your phone, allow **Install unknown apps** for your browser or file manager if prompted.
3. Open the downloaded `.apk` to install PocketPod.

---

## Getting Started

### Prerequisites

- **Flutter SDK** compatible with Dart `^3.12.2`
- **Android SDK** (`minSdk 24` / Android 7.0+) & **JDK 17**
- Physical Android device or emulator (hardware 5-band EQ and lock-screen media widgets require Android)

### Clone & Run

```bash
git clone https://github.com/IHKodifier/pocketPod.git
cd pocketPod
flutter pub get
flutter run
```

> **Instant Demo Mode:** PocketPod ships with bundled offline demo tracks (`assets/demo_audio/`) enabled on first launch so you can explore playback, the Vinyl Turntable, Zoom-Lens Scrubber, and Queue immediately — toggle **Demo Library** off in **Settings** whenever you connect your own local music folders.

### Run the Test Suite

PocketPod ships with **112 automated tests across 17 suites** covering audio playback state, 5-band EQ presets, ReplayGain math, lock-screen custom actions, per-track resume persistence (via `sqflite_common_ffi` in-memory SQLite), `.m3u8` parsing, ID3 tag editing, and full screen rendering:

```bash
flutter test
flutter analyze
```

### Build an Optimized Release APK

Release builds enable **R8 code shrinking, obfuscation, and resource shrinking** out of the box:

```bash
flutter build apk --release --split-per-abi
```

The generated APK will be output to `build/app/outputs/flutter-apk/app-<abi>-release.apk`.

---

## Author & Attribution

Created and maintained by **Ihtiram Khattak** · **EnigmaTek Inc.**

- GitHub: [@IHKodifier](https://github.com/IHKodifier)
- Repository: [github.com/IHKodifier/pocketPod](https://github.com/IHKodifier/pocketPod)
- Contact: [EnigmaTek.inc@Gmail.com](mailto:EnigmaTek.inc@Gmail.com)

---

## License

PocketPod is free and open-source software licensed under the **GNU General Public License v3.0 (GPLv3)**. See [LICENSE](LICENSE) for full details.

<sub>&copy; 2026 Ihtiram Khattak &middot; EnigmaTek Inc.</sub>