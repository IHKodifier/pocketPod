# PocketPod — Screens & Interaction Specification (13 Screens)

> **Scope**: All 11 canonical `2026` Google Stitch screens (each designed in both **Daylight** and **Smoked Charcoal** themes) **plus 2 inferred drill-down screens** (`Album Detail` and `Playlist Detail`) built from the identical design language.
> **Strictly Audio-Only v1.0**: No Podcasts, Audiobooks, Compilations, Video, or Genius screens/tabs.
> **Token Reference**: All colors, gradients, radii, typography, and reusable widgets reference [DESIGN_SYSTEM.md](file:///e:/Non_Office/Dev_Space/vibe_skool/pocket_pod/docs/design/DESIGN_SYSTEM.md).

---

## Navigation Architecture & Route Map

### Persistent Shell (`StatefulShellRoute`)
4 root tabs in the Material 3 Bottom Navigation Bar (`PocketPodBottomNav`), with `PocketPodMiniPlayer` floating directly above it whenever a track is loaded:
1. **`/playlists`** — Playlists Tab *(Screen 8)* → pushes `/playlists/:playlistId` *(Screen 13: Playlist Detail)*
2. **`/artists`** — Artists Tab *(Screen 1)* → pushes `/artists/:artistName` *(Screen 3: Artist Detail)* → pushes `/albums/:albumKey` *(Screen 12: Album Detail)*
3. **`/songs`** — Songs (A–Z) Tab *(Screen 10)*
4. **`/albums`** — Albums Grid Tab *(Screen 9)* → pushes `/albums/:albumKey` *(Screen 12: Album Detail)*

### Full-Screen / Push Routes (Outside Bottom Nav Bar)
- **`/search`** — Global Search Results *(Screen 11 — keeps Mini-Player & Bottom Nav visible or slides cleanly as a shell overlay)*
- **`/now-playing`** — Now Playing *(Screen 2 — full-screen modal slide-up, immersive canvas `#0E0F13` dark, no bottom nav/mini-player)* → pushes `/queue` *(Screen 7: Up Next Queue)*
- **`/settings`** — Settings Hub *(Screen 5 — no bottom nav/mini-player)* → pushes `/settings/folders` *(Screen 4: Watched Folders)* and `/settings/equalizer` *(Screen 6: 5-Band Equalizer)*

### Top-Bar Consistency Rule
- All **4 root library tabs** (`Playlists`, `Artists`, `Songs`, `Albums`) share the unified top utility row:
  - **Left**: `36 × 36` circular `Settings` chip (`settings`) + `36 × 36` circular `Search` chip (`search`, `gap: 6 dp`). *(Unifies Stitch's `Artists` screen — which had a prototype `"← Music"` back button — with `Playlists`, `Albums`, and `Songs`.)*
  - **Right**: Quick `Charcoal / Daylight` theme toggle pill (`h: 32 dp`) + `Now Playing` blue gradient pill (`h: 34 dp`, shown when `currentTrack != null`).

---

## Screen 1 — Artists Tab
- **Stitch Source**: `01_artists_light.html` & `01_artists_dark.html` (`iPod Music 2026 — Android Adaptation`)
- **Route**: `/artists` (Bottom Nav tab 2 active: `Artists` pill highlighted)
- **Canvas**: Standard (`bgCanvas` `#F4F6FA` / `#111111` + ambient mesh)
- **Persistent Chrome**: Top Bar + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1**: Left: Settings circular `m3-chip` (`36 × 36`) + Search circular `m3-chip` (`36 × 36`). Right: Quick Theme pill + `Now Playing` `apple-blue-2026` pill.
   - **Row 2 (`px: 8`)**: Baseline-aligned `Artists` (`displayTitle`, `26 sp` Bold) on left; library summary (`<N> Artists · <Primary Format>`, e.g., `7 Artists · FLAC` or `6 Artists · WAV`, `12 sp` Medium `textSecondary`) on right.
2. **Main Scrollable List** (`ListView.separated`, `padding: EdgeInsets.fromLTRB(14, 10, 14, 8)`, separator `8 dp`):
   - **Artist Row Card (`PocketPodRowCard`, `radius: 16`, `px: 14, py: 11`)**:
     - If artist contains the currently playing track (or is actively selected): styled with `row-card-selected` (`apple-blue-2026` gradient, white text, translucent white avatar box `bg-white/20 border-white/30`).
     - Otherwise: `row-card` (`cardBg`, `1px cardBorder`).
     - **Leading (`44 × 44`, `radius: 12`)**: Artist artwork thumbnail if available; otherwise deterministic gradient swatch with bold 2-letter initials (`14–15 sp` Bold white, e.g., `DP`, `AI`, `JU`, `PH`, `RH`, `TS`).
     - **Center (`gap: 12` from leading, `Expanded`)**:
       - Title: Artist name (`16 sp` SemiBold, `-0.1` tracking, ellipsis).
       - Subtitle: `<N> Albums · <M> Songs` (+ ` · 24-bit` if `ArtistSummary.isHiRes == true`, `12 sp` Regular).
     - **Trailing**: `chevron_right` (`20 dp`, `ml: 8`).

### Sample Content & Empty State
- **Sample Rows (Stitch reference)**: `Daft Punk` (`3 Albums · 38 Songs · 24-bit`, selected blue), `Air` (`2 Albums · 21 Songs`), `Justice` (`1 Album · 12 Songs`), `Phoenix` (`2 Albums · 20 Songs`), `Radiohead` (`4 Albums · 46 Songs`), `The Strokes` (`2 Albums · 22 Songs`).
- **Empty State** (if Demo Library is off and no folders indexed): Centered card with `person_outline` icon badge, `"No Artists Yet"`, and `"Add Music Folder"` `apple-blue-2026` CTA button opening Watched Folders.

### Interactive Flows
- Tap artist card → pushes **Screen 3: Artist Detail** (`/artists/:artistName`).
- Long-press artist card → compact bottom sheet (`Play All`, `Shuffle Artist`, `Add to Up Next`).

---

## Screen 2 — Now Playing
- **Stitch Source**: `02_now_playing_light.html` & `02_now_playing_dark.html`
- **Route**: `/now-playing` (Full-screen vertical modal slide-up)
- **Canvas**: Immersive (`bgCanvas` `#F4F6FA` Light / `#0E0F13` Charcoal, centered radial glow behind artwork at `50% 24%`)
- **Persistent Chrome**: Compact 56dp Top Bar only (NO Mini-Player, NO Bottom Nav Bar)

### Layout & Widget Hierarchy
1. **Compact Single-Row Top Bar** (`h: 56`, `px: 12`):
   - **Left**: `40 × 40` circular back/dismiss button (`arrow_back` / `keyboard_arrow_down`, `22 dp`).
   - **Center**: Vertical stack — queue position (`3 of 14`, `12 sp` SemiBold `tracking: 0.2`, `textPrimary`, tabular) over audio badge (`24-BIT · FLAC` or `16-BIT · WAV`, `10 sp` Medium uppercase `tracking: 0.3`, `textSecondary`).
   - **Right (`gap: 6`)**: Compact Quick Theme pill (`h: 30, px: 10`, `7 × 7` dot, `11 sp` SemiBold) + `36 × 36` circular `queue_music` button (`20 dp`, opens **Screen 7: Up Next Queue**).
2. **Main Stage** (`px: 26, pt: 12, pb: 10`, `MainAxisAlignment.spaceBetween`, centered column):
   - **Hero Artwork + Subtle Mirror Reflection**:
     - Square artwork container (`264 × 264 dp` on 390w, responsive `min(264, screenWidth - 110)` for smaller screens), `radius: 20 dp`, deep elevation shadow (`--art-shadow`). Displays embedded album artwork or stylized gradient fallback.
     - **Mirror Reflection (`h: 28 dp`, `-4 dp` top overlap)**: Vertically flipped (`scaleY(-1)`), `opacity: 0.24`, bottom-masked with vertical fade (`rgba(0,0,0,0.65)` → `transparent` at 55%) via Flutter `ShaderMask`.
   - **Track Metadata** (`-mt: 8`, centered):
     - Track Title (`22 sp` Bold, `-0.4` tracking, `26 sp` line-height, `textPrimary`, single line marquee/ellipsis).
     - Artist & Album (`14 sp` Regular, `18 sp` line-height, `textSecondary`, e.g., `Daft Punk — Discovery`, `mt: 2`). Tapping navigates to Artist/Album Detail.
   - **Progress Scrubber Row + Timestamps** (`gap: 4`):
     - Horizontal row (`gap: 10`):
       - Left: `32 × 32` circular `m3-chip` **Previous Track** (`skip_previous`, `18 dp`).
       - Center (`Expanded`): `20 dp` touch-target custom slider (`5 dp` track height, `#058CF5` → `#015DE6` active fill, `16 × 16` tactile radial-gradient thumb).
       - Right: `32 × 32` circular `m3-chip` **Next Track** (`skip_next`, `18 dp`).
     - Timestamp row (`px: 42`, `12 sp` Medium tabular, `textSecondary`): Elapsed (`2:14`) on left, Remaining (`-2:44`) on right.
   - **Primary Transport Bar** (`px: 4`, `MainAxisAlignment.spaceBetween`):
     - **Shuffle Toggle** (`40 × 40`, `shuffle` `21 dp`): `#058CF5` when enabled, `textSecondary` when off.
     - **Seek Backward** (`52 × 52` circle, `transportBtnBg`, icon `replay_10` `28 dp`, dynamically adapts label/icon to `AppSettings.seekStepSeconds`: `5s` / `10s` / `15s` / `30s`).
     - **Play / Pause Hero CTA** (`68 × 68` circle, `apple-blue-2026` gradient + deep blue shadow, white `pause` / `play_arrow` `34 dp`).
     - **Seek Forward** (`52 × 52` circle, `transportBtnBg`, icon `forward_10` `28 dp`, dynamically adapts to `seekStepSeconds`).
     - **Repeat Cycle Toggle** (`40 × 40`, `repeat` / `repeat_one` `21 dp`): cycles `Off` (`textSecondary`) → `Repeat All` (`#058CF5`) → `Repeat One` (`#058CF5` + `repeat_one`).
   - **Volume & Audio Output Footer** (`gap: 12`):
     - **Volume Row** (`gap: 10`): `volume_down` (`18 dp`, `textSecondary`) + custom `4 dp` volume slider (`14 × 14` tactile thumb, bound to player volume) + `volume_up` (`18 dp`, `textSecondary`).
     - **Audio Output Pill** (centered `m3-chip`, `h: 30, px: 12`, `11 sp` SemiBold, `gap: 5`): `headphones` icon (`15 dp`, `#058CF5`) + current route label (e.g., `Phone Speaker`, `Bluetooth Audio`, `Wired Headphones`, `Pixel Buds Pro 2`). Tapping shows an audio output / quick EQ sheet (includes shortcut to **5-Band Equalizer**).

### Interactive Flows
- Scrubbing updates elapsed/remaining live and seeks on release.
- Prev Track: if `position > 3s`, restarts current track; else skips to previous queue item.
- Swipe down on artwork or tap Back → dismisses Now Playing back to underlying screen.

---

## Screen 3 — Artist Detail
- **Stitch Source**: `03_artist_detail_light.html` & `03_artist_detail_dark.html` *(note: Stitch's `03_artist_detail` showcases an album/artist drill-down header + numbered tracklist; PocketPod uses this template across both **Artist Detail** and **Album Detail**)*
- **Route**: `/artists/:artistName` (inside Artists branch; Bottom Nav `Artists` active)
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Top Bar + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Expanded Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 10`)**: Left: `40 × 40` Back button + `Artists` (`14 sp` SemiBold `textSecondary`). Right: Quick Theme pill + `Now Playing` pill.
   - **Hero Header (`px: 8`, `gap: 14`)**:
     - Left: `88 × 88` rounded-[16px] artist visual tile (representative album art or deterministic gradient swatch with bold initials, `shadow-md`, `1px` ring).
     - Right (`Expanded`):
       - Eyebrow: `Artist` (`12 sp` SemiBold `#058CF5`, `tracking: 0.2`).
       - Title: Artist Name (`22 sp` Bold, `-0.4` tracking, `textPrimary`, e.g., `Daft Punk`).
       - Metadata: `<N> Albums · <M> Songs · <Format>` (`12 sp` Regular `textSecondary`, `mt: 2`).
       - Action Pills (`mt: 8, gap: 8`):
         - **`Shuffle`** (`apple-blue-2026`, `h: 30, px: 12`, `shuffle` `15 dp` + `12 sp` SemiBold white).
         - **`Play All`** (`m3-chip`, `h: 30, px: 11`, `play_arrow` `15 dp` + `12 sp` SemiBold).
2. **Main Scrollable Body** (`px: 14, pt: 10, pb: 8`):
   - **Albums Strip** (if artist has `>= 1` album):
     - Section header `ALBUMS` (`11 sp` Bold uppercase `tracking: 0.6`, `px: 4, mb: 6`).
     - Horizontal `ListView` (`h: 158 dp`, `gap: 10 dp`) of compact square album cards (`w: 116 dp`, `radius: 16`, `p: 8`) showing album art (`radius: 10`), title (`13 sp` Bold), and year/song count (`11 sp`). Tapping opens **Screen 12: Album Detail**.
   - **All Songs Section** (`mt: 12`):
     - Section header `ALL SONGS` (`11 sp` Bold uppercase `tracking: 0.6`, `px: 4, mb: 6`).
     - Numbered track cards (`gap: 6`, `radius: 14`, `px: 14, py: 11`):
       - Leading (`w: 20`): Two-digit tabular index (`01`, `02`, `13 sp` SemiBold `textSecondary`), replaced by white `equalizer` icon (`18 dp`) when currently playing.
       - Center (`gap: 12`): Song title (`15 sp` SemiBold) + optional small album subtitle if multiple albums exist.
       - Trailing (`ml: 8`): Duration (`5:20`, `12 sp` Medium tabular).
       - Active playing row adopts `row-card-selected` (`apple-blue-2026` gradient, white text).

### Interactive Flows
- Tap `Shuffle` → shuffles all tracks by this artist into queue and starts playback.
- Tap `Play All` → loads artist tracks in album/track order and plays from track 1.
- Tap any track → starts playback at that track with the artist's tracks as queue.
- Tap any album card → pushes **Screen 12: Album Detail**.

---

## Screen 4 — Watched Folders
- **Stitch Source**: `04_watched_folders_light.html` & `04_watched_folders_dark.html`
- **Route**: `/settings/folders`
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Top Bar + Footer hint (NO Mini-Player, NO Bottom Nav Bar)

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 14`):
   - **Row 1 (`mb: 10`)**: Left: `40 × 40` Back button + `Settings` (`14 sp` SemiBold `textSecondary`). Right: Quick Theme pill + **`Add Folder`** (`apple-blue-2026`, `h: 34, px: 12`, `create_new_folder` `16 dp` + `Add Folder` `12 sp` SemiBold white).
   - **Row 2 (`px: 8`)**: `Watched Folders` (`26 sp` Bold) + subtitle `Auto-indexes music dropped via USB or SD card` (`12 sp` Medium `textSecondary`, `mt: 3`).
2. **Main Scrollable Body** (`px: 16, pt: 14, pb: 8`, `gap: 16`):
   - **Library Scan Summary Card** (`surface-card`, `radius: 18, p: 14`, row):
     - Left: Bold track count (`1,428 Tracks`, `16 sp` Bold tabular) + pill badge (`42.6 GB`, `11 sp` SemiBold, `badgeBg`/`badgeText`, `px: 7, py: 2`) on row 1; status line (`Watching 3 folders · Synced just now`, `12 sp` Regular `textSecondary`) on row 2.
     - Right: **`Rescan`** button (`apple-blue-2026`, `h: 34, px: 12`, `sync` icon — spins while scanning — + `Rescan` / `Scanning...`).
   - **Storage Locations Section** (`gap: 8`):
     - Header (`px: 4`): `STORAGE LOCATIONS` (`12 sp` Bold uppercase `tracking: 0.5`) on left, `Tap switch to pause` (`11 sp` Medium `textSecondary`) on right.
     - **Folder Cards** (`surface-card`, `radius: 16, px: 14, py: 12`, `gap: 10`):
       - Leading icon tile (`40 × 40, radius: 12`):
         - Internal Music: `apple-blue-2026` + `folder_open` (`20 dp`)
         - SD Card: Steel Blue `#6D84A2 → #2D4463` (or Charcoal `#3A3A3A → #111111` when paused) + `sd_card` (`20 dp`)
         - Downloads / USB: Deep Slate `#4D6687 → #1A293D` + `download` / `usb` (`20 dp`)
       - Center: Folder display path (`/Internal/Music`, `15 sp` SemiBold) + inline storage badge (`Internal` in `badgeBg/badgeText`, or `SD Card` / `USB` in `sdBadgeBg/sdBadgeText`, `10 sp` SemiBold `px: 6, py: 1`); subtitle (`612 tracks · FLAC, ALAC, MP3` or `Paused · 18 files`, `12 sp` `textSecondary`).
       - Trailing: `PocketPodSwitch` (`46 × 26`).
       - Long-press or swipe-left on folder card → `Remove Folder` confirmation dialog.
   - **Sync Rules Section** (`gap: 8`):
     - Header (`px: 4`): `SYNC RULES` (`12 sp` Bold uppercase `tracking: 0.5`).
     - Grouped Card (`surface-card`, `radius: 16`):
       1. `Auto-scan on USB / MTP drop` / `Detect new files from laptop immediately` + `PocketPodSwitch`.
       2. `Ignore clips under 30s` / `Skip ringtones and notification sounds` + `PocketPodSwitch`.
3. **Footer Hint** (`pt: 4, pb: 8 + bottomSafeArea`, centered):
   - `Drag & drop audio files into any active folder via USB` (`11 sp` Medium `textSecondary`).

### Interactive Flows
- Tap `Add Folder` → checks/requests storage/audio permission (`permission_handler`), opens native directory picker (`file_picker`), persists `WatchedFolder`, immediately triggers incremental scan.
- Toggle folder switch → enables/pauses indexing of that folder and updates active track catalog.
- Tap `Rescan` → runs `LibraryScanner.scanAll()`, animates sync icon, updates count & timestamp.

---

## Screen 5 — Settings Hub (Adapted for PocketPod v1.0)
- **Stitch Source**: `05_settings_hub_light.html` & `05_settings_hub_dark.html`
- **Route**: `/settings`
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Top Bar + Privacy Footer (NO Mini-Player, NO Bottom Nav Bar)
- **Explicit User-Approved Adaptations Applied**:
  - Brand/version text in header updated from `"iPod Music · v2.6"` → **`PocketPod · v1.0`**.
  - **Shake to Shuffle is COMPLETELY OMITTED** (removed from UI and settings).
  - Added **Demo Library** toggle under **Library & Storage**.
  - Updated **Equalizer (EQ)** subtitle to **`5-band · Flat, Rock, Acoustic, Bass Boost`**.
  - Updated **Seek Step Interval** cycle to **`5s / 10s / 15s / 30s`**.
  - Added **Theme Mode** segmented selector (**Light** | **Charcoal** | **System**) under **Appearance**.

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 8`)**: Left: `40 × 40` Back button + `Library` (`14 sp` SemiBold `textSecondary`). Right: Quick Theme pill + `Now Playing` pill.
   - **Row 2 (`px: 8`)**: `Settings` (`26 sp` Bold) on left; **`PocketPod · v1.0`** (`12 sp` Medium `textSecondary`) on right.
2. **Main Scrollable Grouped List** (`px: 16, pt: 12, pb: 8`, `gap: 14`):
   - **Section 1 — `LIBRARY & STORAGE`** (`11 sp` Bold uppercase `tracking: 0.6`, `px: 4`):
     - Grouped `surface-card` (`radius: 16`) with 3 rows (`px: 14, py: 11`, `1px cardBorder` dividers):
       1. **Watched Folders** *(Navigation Row)*: Icon `34 × 34` (`radius: 10`, `apple-blue-2026`, `folder_open` `18 dp`) | Title `Watched Folders` (`14 sp` SemiBold) | Subtitle `<N> active · <M> tracks indexed` (`11 sp` `textSecondary`) | Trailing `chevron_right` (`20 dp`). Tapping pushes `/settings/folders`.
       2. **USB / SD Auto-Scan** *(Switch Row)*: Icon `34 × 34` (Steel Blue `#6D84A2 → #2D4463`, `usb` `18 dp`) | Title `USB / SD Auto-Scan` | Subtitle `Sync new files dropped from laptop` | Trailing `PocketPodSwitch` (`usbSdAutoScan`).
       3. **Demo Library** *(Switch Row — Adaptation)*: Icon `34 × 34` (Deep Slate `#4D6687 → #1A293D`, `library_music` `18 dp`) | Title `Demo Library` | Subtitle `Include 6 built-in playable audio tracks` | Trailing `PocketPodSwitch` (`demoLibraryEnabled`, default `true`).
   - **Section 2 — `PLAYBACK & AUDIO`**:
     - Grouped `surface-card` (`radius: 16`) with 4 rows:
       1. **Equalizer (EQ)** *(Navigation Row)*: Icon `34 × 34` (Deep Slate `#4D6687 → #1A293D`, `graphic_eq` `18 dp`) | Title `Equalizer (EQ)` | Subtitle `5-band · Flat, Rock, Acoustic, Bass Boost` | Trailing: current preset name (`Flat` / `Electronic` / `Off`, `12 sp` Medium `textSecondary`) + `chevron_right`. Tapping pushes `/settings/equalizer`.
       2. **Gapless Playback** *(Switch Row)*: Icon `34 × 34` (Smoked Charcoal `#3A3A3A → #111111`, `all_inclusive` `18 dp`) | Title `Gapless Playback` | Subtitle `Seamless live & concept albums` | Trailing `PocketPodSwitch` (`gaplessPlayback`).
       3. **Sound Check (ReplayGain)** *(Switch Row)*: Icon `34 × 34` (Steel Blue `#6D84A2 → #2D4463`, `volume_up` `18 dp`) | Title `Sound Check (ReplayGain)` | Subtitle `Normalize volume across tracks` | Trailing `PocketPodSwitch` (`replayGainEnabled`).
       4. **Seek Step Interval** *(Cycle Row)*: Icon `34 × 34` (`apple-blue-2026`, `forward_10` `18 dp`) | Title `Seek Step Interval` | Subtitle `Forward & backward skip buttons` | Trailing pill badge (`5s / 5s`, `10s / 10s`, `15s / 15s`, `30s / 30s`, `11 sp` SemiBold, `badgeBg`/`badgeText`, `px: 8, py: 3`). Tapping cycles through `[5, 10, 15, 30]`.
   - **Section 3 — `APPEARANCE`** *(Adaptation — replaces Shake to Shuffle)*:
     - Grouped `surface-card` (`radius: 16`) with 1 row (`px: 14, py: 12`):
       1. **Theme Mode** *(Segmented Row)*:
          - Top header row (`gap: 12`): Icon `34 × 34` (Zinc Graphite `#52525B → #18181B`, `contrast` `18 dp`) | Title `Theme Mode` (`14 sp` SemiBold) | Subtitle `Syncs with the top-bar quick switch` (`11 sp` `textSecondary`).
          - Bottom full-width `PocketPodSegmentedControl` (`mt: 10`, `h: 34`): **`Light`** | **`Charcoal`** | **`System`**. Active segment renders in `apple-blue-2026` gradient with white text.
3. **Footer Caption** (`pt: 2, pb: 8 + bottomSafeArea`, centered):
   - `100% Local · No Account Required` (`11 sp` Medium `textSecondary`).

---

## Screen 6 — 5-Band Hardware Equalizer (Adapted from Stitch 10-Band EQ)
- **Stitch Source**: `06_equalizer_light.html` & `06_equalizer_dark.html`
- **Route**: `/settings/equalizer`
- **Canvas**: Standard (`bgCanvas` + ambient mesh; Charcoal `--bg-mesh-1` slightly richer at `0.18`)
- **Persistent Chrome**: Top Bar only (NO Mini-Player, NO Bottom Nav Bar)
- **Explicit User-Approved Adaptations Applied**:
  - Adapted cleanly from 10 simulated bands to a real **5-band hardware equalizer** backed by Android `AndroidEqualizer` (with safe graceful disabled/fallback message on platforms without hardware EQ): **`60Hz`**, **`230Hz`**, **`910Hz`**, **`3.6kHz`**, **`14kHz`** (or dynamically labeled from hardware `centerFrequency` when available).
  - Fake Preamp card removed so every interactive slider corresponds 1:1 to real hardware DSP bands; the **`Reset`** chip moves cleanly into the EQ Graph Card header bar.
  - Presets updated to the 7 approved presets: **`Flat`**, **`Rock`**, **`Acoustic`**, **`Bass Boost`**, **`Jazz`**, **`Vocal`**, **`Electronic`** (plus automatic `Custom` state when any band slider is manually dragged).

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 8`)**: Left: `40 × 40` Back button + `Settings` (`14 sp` SemiBold `textSecondary`). Right (`gap: 8`): Quick Theme pill + Master EQ `PocketPodSwitch` (`46 × 26`).
   - **Row 2 (`px: 8`)**: `Equalizer` (`26 sp` Bold) on left; active preset status (`Electronic · Active` or `Flat · 0.0 dB` or `Bypassed`, `12 sp` SemiBold `#058CF5`, `textSecondary` when disabled) on right.
2. **Main Scrollable Body** (`px: 16, pt: 12, pb: 12`, `gap: 14`):
   - **5-Band Graphic Equalizer Card** (`surface-card`, `radius: 18, p: 14`, `gap: 12`):
     - **Card Top Utility Row**:
       - Left: Scale range markers (`+15 dB` · `0 dB` · `-15 dB` — dynamically formatted from hardware `minDecibels`/`maxDecibels`, `10 sp` SemiBold tabular `textSecondary`).
       - Right: **`Reset`** pill (`m3-chip`, `h: 28, px: 10`, `11 sp` SemiBold) — resets all 5 bands to `0.0 dB` (`Flat`).
     - **EQ Graph & 5 Vertical Hardware Sliders** (`h: 210 dp`, `px: 8`, `Opacity(0.45)` + `IgnorePointer` when Master EQ switch is OFF):
       - **Reference Gridlines**: Horizontal dashed top (`+max dB`), solid middle (`0 dB`), dashed bottom (`-max dB`) in `eqGridLine`.
       - **Smooth Response Curve (`CustomPaint`)**: Quadratic Bezier spline connecting all 5 band gain points with `#058CF5` `2 dp` rounded stroke and vertical linear gradient fill underneath (`rgba(5,140,245,0.22)` → `rgba(1,93,230,0.02)`).
       - **5 Evenly Spaced Vertical Fader Columns** (`w: 48 dp` comfortable thumb hit target each, `MainAxisAlignment.spaceAround`):
         - Live dB readout above track (`+4.5` / `0.0` / `-2.0`, `10 sp` SemiBold tabular `#058CF5` when non-zero, `textSecondary` at `0.0`).
         - Vertical track (`w: 6 dp`, `h: 156 dp`, `radiusFull`, `sliderTrackBg`), filled vertically from bottom (or center `0 dB` origin) with `#058CF5 → #015DE6`, plus `16 × 16` tactile radial-gradient `eq-thumb`.
         - Frequency label below track (`11 sp` SemiBold tabular `textSecondary`): **`60Hz`**, **`230Hz`**, **`910Hz`**, **`3.6kHz`**, **`14kHz`**.
   - **Presets Grid Section** (`gap: 8`):
     - Header (`px: 4`): `PRESETS` (`11 sp` Bold uppercase `tracking: 0.6`) on left, `Tap to apply` (`11 sp` Medium `textSecondary`) on right.
     - **2-Column Preset Grid** (`gap: 8`, `childAspectRatio` yielding `~46 dp` button height, `radius: 14, px: 14, py: 11`):
       - Selected preset uses `preset-selected` (`apple-blue-2026` gradient, white `14 sp` SemiBold title, trailing white `check` `16 dp`).
       - Unselected preset uses `surface-card` (`textPrimary` `14 sp` SemiBold title, trailing `11 sp` descriptor in `textSecondary`):

| Preset | Descriptor | 60Hz | 230Hz | 910Hz | 3.6kHz | 14kHz |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| **Flat** | `0 dB` | `0.0` | `0.0` | `0.0` | `0.0` | `0.0` |
| **Rock** | `Punchy` | `+4.5` | `+2.0` | `-1.5` | `+3.0` | `+4.5` |
| **Acoustic** | `Warm` | `+3.0` | `+1.5` | `+1.0` | `+3.0` | `+1.5` |
| **Bass Boost** | `+6 dB` | `+6.0` | `+4.0` | `0.0` | `0.0` | `0.0` |
| **Jazz** | `Smooth` | `+2.5` | `+1.0` | `-1.0` | `+2.0` | `+3.0` |
| **Vocal** | `Mids` | `-2.0` | `+1.0` | `+4.5` | `+3.5` | `-1.0` |
| **Electronic** | `Bright` | `+5.0` | `+2.5` | `-1.0` | `+3.5` | `+5.0` |

*(Gains are clamped at runtime to hardware `[minDecibels, maxDecibels]`.)*

---

## Screen 7 — Up Next Queue
- **Stitch Source**: `07_up_next_queue_light.html` & `07_up_next_queue_dark.html`
- **Route**: `/queue` (pushed from Now Playing top-right `queue_music` button)
- **Canvas**: Immersive (`bgCanvas` `#F4F6FA` Light / `#0E0F13` Charcoal, `cardBg` `#1B1C22` dark)
- **Persistent Chrome**: Top Bar + Bottom Action Dock (NO Mini-Player, NO Bottom Nav Bar)

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 8`)**: Left: `40 × 40` Back button + `Now Playing` (`14 sp` SemiBold `textSecondary`). Right (`gap: 6`): Compact Quick Theme pill (`h: 30`) + **`Clear`** chip (`m3-chip`, `h: 30, px: 11`, `clear_all` `15 dp` + `Clear` `11 sp` SemiBold).
   - **Row 2 (`px: 8`)**: `Up Next` (`26 sp` Bold) on left; `<N> Queued · <M> mins` (`12 sp` Medium `textSecondary`) on right.
2. **Main Content** (`px: 16, pt: 12, pb: 8`, `gap: 12`):
   - **Active Now Playing Card** (`apple-blue-2026`, `radius: 18, p: 12`):
     - Leading: `48 × 48` (`radius: 12`) translucent white container (`bg-white/20 border-white/30`) with `equalizer` (`24 dp`, white) or mini artwork overlay.
     - Center (`gap: 12`): `NOW PLAYING` eyebrow (`10 sp` Bold uppercase `tracking: 0.6`, `whiteSubtle`), Track title (`16 sp` Bold white), Artist & live elapsed/total (`Daft Punk · 2:14 / 4:58`, `12 sp` `whiteSubtle`).
     - Trailing: Total duration (`4:58`, `12 sp` SemiBold tabular `rgba(255,255,255,0.90)`).
   - **Section Header (`px: 4`)**: `NEXT IN QUEUE` (`11 sp` Bold uppercase `tracking: 0.6`) on left; `Drag to reorder` / `Tap to play next` (`11 sp` Medium `textSecondary`) on right.
   - **Reorderable Queue List** (`ReorderableListView`, `gap: 8`):
     - Each row (`row-card`, `radius: 15, px: 12, py: 10`):
       - Leading: `40 × 40` (`radius: 10`) album art or deterministic gradient swatch with 2-letter artist initials (`13 sp` Bold white).
       - Center (`gap: 12`): Track title (`14 sp` SemiBold `textPrimary`) + `Artist · Duration` (`12 sp` Regular `textSecondary`).
       - Trailing: `drag_handle` (`20 dp`, `textSecondary`) wrapped in `ReorderableDragStartListener`.
       - Swipe-to-dismiss removes item from upcoming queue.
3. **Bottom Action Dock** (`bottomDockBg`, `BackdropFilter(sigma: 20)`, `1px topBarBorder`, `px: 16, pt: 10, pb: 8 + bottomSafeArea`):
   - Left: **`Save as Playlist`** pill (`m3-chip`, `h: 38, px: 14`, `playlist_add` `17 dp` + `12 sp` SemiBold) → opens create-playlist dialog saving current queue tracks.
   - Right (`gap: 8`): `40 × 40` circular `apple-blue-2026` Play/Pause button (`22 dp` white) + `40 × 40` circular `m3-chip` Next Track button (`skip_next` `22 dp`).

---

## Screen 8 — Playlists Tab
- **Stitch Source**: `08_playlists_light.html` & `08_playlists_dark.html`
- **Route**: `/playlists` (Bottom Nav tab 1 active: `Playlists` pill highlighted)
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Top Bar + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 8`)**: Left: Settings circular `m3-chip` (`36 × 36`) + Search circular `m3-chip` (`36 × 36`). Right: Quick Theme pill + `Now Playing` pill.
   - **Row 2 (`px: 6`)**: `Playlists` (`26 sp` Bold) on left; **`+ New`** pill (`m3-chip`, `h: 30, px: 11`, `add` `16 dp` + `New` `12 sp` SemiBold) on right.
2. **Main Scrollable List** (`px: 14, pt: 10, pb: 8`, `gap: 8`):
   - **Playlist Row Cards** (`PocketPodRowCard`, `radius: 16, px: 14, py: 11`):
     - Leading (`44 × 44, radius: 12`): Distinct icon & gradient per `Playlist.kind`:
       - **On-The-Go** (`onTheGo`): `row-card-selected` when active (or `apple-blue-2026`), `queue_music` (`22 dp`).
       - **Top 25 Most Played** (`smartMostPlayed`): Apple Blue `#058CF5 → #015DE6`, `star` (`21 dp`).
       - **Recently Added** (`smartRecentlyAdded`): Steel Blue `#6D84A2 → #2D4463`, `schedule` (`21 dp`).
       - **Imported `.m3u8`** (`m3u8`): Deep Slate `#4D6687 → #1A293D`, `sd_card` (`21 dp`), subtitle includes `.m3u8`.
       - **Custom User Playlists** (`custom`): Smoked Charcoal `#3A3A3A → #111111` or Zinc Graphite `#52525B → #18181B`, `nightlight` / `headphones` / `queue_music` (`21 dp`).
     - Center (`gap: 12`): Playlist name (`16 sp` SemiBold, `-0.1` tracking) + subtitle (`6 Songs · 24 mins` / `25 Songs · Smart List` / `34 Songs · .m3u8 · SD Card`, `12 sp`).
     - Trailing: `chevron_right` (`20 dp`).

### Interactive Flows
- Tap **`+ New`** → bottom sheet/dialog with name field → creates custom playlist in SQLite and opens **Screen 13: Playlist Detail** to add tracks.
- Tap any playlist → pushes **Screen 13: Playlist Detail** (`/playlists/:playlistId`).
- Long-press custom playlist → `Rename`, `Play All`, `Shuffle`, `Delete`.

---

## Screen 9 — Albums Grid Tab
- **Stitch Source**: `09_albums_grid_light.html` & `09_albums_grid_dark.html`
- **Route**: `/albums` (Bottom Nav tab 4 active: `Albums` pill highlighted)
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Top Bar + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 8`)**: Left: Settings circular `m3-chip` (`36 × 36`) + Search circular `m3-chip` (`36 × 36`). Right: Quick Theme pill + `Now Playing` pill.
   - **Row 2 (`px: 6`)**: `Albums` (`26 sp` Bold) on left; **Sort Toggle Pill** (`m3-chip`, `h: 30, px: 11`, `sort` `15 dp` + label `A–Z` / `Year` / `Artist`, `11 sp` SemiBold) on right.
2. **Main 2-Column Artwork Grid** (`GridView.builder`, `padding: EdgeInsets.fromLTRB(14, 12, 14, 8)`, `crossAxisCount: 2`, `crossAxisSpacing: 12`, `mainAxisSpacing: 12`, `childAspectRatio: 0.78`):
   - **Album Card** (`radius: 18, p: 9, gap: 8`):
     - Default: `album-card` (`cardBg`, `1px cardBorder`, shadow `0 2px 8px rgba(15,23,42,0.04)`).
     - Currently Playing Album: `album-card-selected` (`apple-blue-2026` gradient, `1px rgba(255,255,255,0.28)` border, blue shadow `0 10px 22px -6px rgba(1,93,230,0.48)`, white title & `white/85` subtitle).
     - **Square Artwork (`AspectRatio(1)`, `radius: 12`)**:
       - Embedded cover art or stylized deterministic gradient graphic.
       - Optional top-right hi-res badge (`top: 6, right: 6, px: 6, py: 2, radiusFull`, `rgba(0,0,0,0.55)`, `9 sp` Bold white: `24-BIT` or `FLAC`).
     - **Metadata (`px: 2`)**:
       - Album title (`14 sp` Bold, single line ellipsis).
       - Subtitle (`<Artist> · <N> Songs`, `12 sp` Regular, single line ellipsis).

### Interactive Flows
- Tap Sort chip → cycles `A–Z` → `Year` → `Artist` and re-sorts grid immediately.
- Tap album card → pushes **Screen 12: Album Detail** (`/albums/:albumKey`).
- Long-press album card → quick actions (`Play Album`, `Shuffle Album`, `Add to Queue`).

---

## Screen 10 — Songs (A–Z) List Tab
- **Stitch Source**: `10_songs_list_light.html` & `10_songs_list_dark.html`
- **Route**: `/songs` (Bottom Nav tab 3 active: `Songs` pill highlighted)
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Top Bar (with Quick Search) + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Expanded Top App Bar** (`px: 12, pt: 6, pb: 10`):
   - **Row 1 (`mb: 8`)**: Left: Settings circular `m3-chip` (`36 × 36`) + Search circular `m3-chip` (`36 × 36`). Right: Quick Theme pill + `Now Playing` pill.
   - **Row 2 (`px: 6`)**: Left: `Songs` (`26 sp` Bold) + baseline-aligned live count (`486 tracks` or `N matches`, `12 sp` Medium tabular `textSecondary`, `gap: 8`). Right: **`Shuffle All`** pill (`m3-chip`, `h: 30, px: 11`, `shuffle` `15 dp` + `Shuffle All` `11 sp` SemiBold).
   - **Row 3 — Inline Quick Filter Bar** (`mt: 8, px: 2`): `PocketPodSearchBar` (`h: 36, px: 12, radiusFull`, placeholder `Filter songs, artists, albums...`). Filters the Songs list live as user types; includes clear (`close`) button and optional "Search entire library" action to jump to **Screen 11**.
2. **Main Alphabetical Grouped List + A–Z Scrubber Rail** (`Stack`):
   - **Grouped List** (`padding: EdgeInsets.fromLTRB(14, 8, 36, 6)` — extra `36 dp` right padding reserves clean lane for the A–Z rail):
     - Sections grouped by first letter (`A`..`Z`, `#`), separated by `6 dp`.
     - **Section Eyebrow**: `px: 6, pb: 3`, `11 sp` Bold uppercase `tracking: 0.6`, `sectionLabel`.
     - **Grouped Card** (`song-card`, `radius: 16`, `clipBehavior: Clip.antiAlias`):
       - Each song row (`px: 13, py: 8`, `1px rowDivider` between rows):
         - Default: Title (`14 sp` SemiBold `textPrimary`) + `Artist · Album` (`12 sp` Regular `textSecondary`) on left; tabular duration (`3:27`, `12 sp` Medium `textSecondary`) on right.
         - **Currently Playing Row (`song-row-selected`)**: Full-bleed `apple-blue-2026` gradient, leading white `equalizer` (`17 dp`, `gap: 9`), white `14 sp` Bold title, `white/85` subtitle, optional `24-BIT` / `FLAC` pill (`bg-white/20, px: 5, py: 1, radius: 4, 9 sp` Bold white) + white `12 sp` SemiBold tabular duration.
   - **Floating A–Z Quick-Scrubber Rail** (`Positioned(right: 6, top: 14, bottom: 10)`):
     - `22 dp` wide translucent capsule (`azRailBg`, `blur: 12`, `1px cardBorder`, `py: 8`).
     - Letters `A`..`Z` + `#` (`9 sp` Bold), active letter highlighted in `#015DE6` (Light) / `#60A5FA` (Charcoal). Tap or vertical drag jumps directly to that alphabetical section with subtle haptic feedback.

### Interactive Flows
- Tap any song row → starts playback from that song with the current filtered/alphabetical Songs list loaded into queue.
- Tap `Shuffle All` → shuffles entire Songs library and plays immediately.
- Long-press song row → quick actions (`Play Next`, `Add to Queue`, `Add to Playlist`, `Go to Artist`, `Go to Album`).

---

## Screen 11 — Global Search Results
- **Stitch Source**: `11_search_results_light.html` & `11_search_results_dark.html`
- **Route**: `/search`
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Search Top Bar + Floating Mini-Player + Bottom Nav Bar *(optional: or pushed cleanly above shell; if shown with Bottom Nav, matches Stitch's 4-slot layout with active Search indicator or returns via Back/Cancel)*

### Layout & Widget Hierarchy
1. **Search Top App Bar** (`px: 12, pt: 6, pb: 10`):
   - **Row 1 (`mb: 8`)**: Left: **`‹ Library`** back pill (`m3-chip`, `h: 34, pl: 8, pr: 12`, `chevron_left` `18 dp` + `Library` `12 sp` SemiBold). Right: Quick Theme pill + `Now Playing` pill.
   - **Row 2 — Active Global Search Input** (`px: 2, gap: 8`):
     - Input pill (`Expanded`, `h: 38, px: 12, radiusFull`, `searchBg`, `1.5px searchBorderFocused`): leading blue `search` (`17 dp`), auto-focused `TextField` (`13 sp` SemiBold, placeholder `Artists, albums, songs, playlists...`), clear (`close` `15 dp`) icon button.
     - Right: `Cancel` text button (`13 sp` SemiBold, `#015DE6` Light / `#60A5FA` Charcoal) — clears and pops back to Library.
   - **Row 3 — Scope Filter Chips** (`mt: 8, px: 2`, horizontal scrollable row, `gap: 6`):
     - 5 pill chips (`h: 28, px: 11..12, radiusFull, 11 sp` SemiBold): **`All`**, **`Artists`**, **`Albums`**, **`Songs`**, **`Playlists`**.
     - Active scope chip uses `apple-blue-2026` with white text; inactive chips use `m3-chip`.
2. **Main Grouped Results** (`px: 14, pt: 8, pb: 6`, `gap: 8`):
   - **Top Result (Best Match Card)** (`sectionLabel`: `TOP RESULT`):
     - Highlighted `apple-blue-2026` card (`radius: 16, px: 12, py: 10`):
       - Leading `42 × 42` circle (`bg-white/20`, `person` / `album` / `music_note` `22 dp` white).
       - Center: Title (`15 sp` Bold white, e.g., `Daft Punk`) + subtitle (`Artist · 3 Albums · 42 Songs`, `12 sp` `white/85`).
       - Trailing **`Play`** pill (`h: 28, px: 10, radiusFull, bg-white/20`, `play_arrow` `15 dp` + `Play` `11 sp` SemiBold white).
   - **Albums Group** (`ALBUMS` + right blue `<N> matches`):
     - Grouped `result-card` (`radius: 16`): rows (`px: 12, py: 8`) with `34 × 34` (`radius: 8`) album thumbnail/gradient, `13.5 sp` SemiBold title, `11.5 sp` `Artist · Year · N Songs`, optional `24-BIT` chip (`chipBg`/`chipText`, `9 sp` Bold), trailing `chevron_right` (`18 dp`).
   - **Songs Group** (`SONGS` + right blue `See all <N>`):
     - Grouped `result-card` (`radius: 16`): rows (`px: 12, py: 8`) with `13.5 sp` SemiBold title, `11.5 sp` `Artist · Album`, trailing tabular duration (`4:58`, `12 sp` Medium).
   - **Playlists Group** (`PLAYLISTS`):
     - Grouped `result-card` (`radius: 16`): rows (`px: 12, py: 8`) with `34 × 34` (`radius: 8`, `chipBg`, `queue_music` `18 dp`), `13.5 sp` SemiBold title, `11.5 sp` `Playlist · N Songs`, trailing `chevron_right` (`18 dp`).
   - **Empty / Initial Query State**: When query is empty, displays recent local search history chips (or quick jump suggestions for top artists/playlists). When query matches 0 items, displays centered `No local results for "<query>"` card.

---

## Screen 12 — Album Detail *(Inferred Drill-Down)*
- **Design Heritage**: Inherits the **exact** Stitch visual layout from `03_artist_detail_light.html` & `03_artist_detail_dark.html` (`Discovery` hero artwork header + numbered tracklist rows).
- **Route**: `/albums/:albumKey` (reachable from Albums Grid, Artist Detail, Search Results, and Now Playing subtitle)
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Expanded Top Bar + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Expanded Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 10`)**: Left: `40 × 40` Back button + contextual parent label (`Albums` or `<Artist Name>`, `14 sp` SemiBold `textSecondary`). Right: Quick Theme pill + `Now Playing` pill.
   - **Hero Album Header (`px: 8, gap: 14`)**:
     - Left: `88 × 88` square album artwork (`radius: 16`, shadow-md, `1px` subtle ring).
     - Right (`Expanded`):
       - Clickable Artist Eyebrow (`12 sp` SemiBold `#058CF5`, `tracking: 0.2`, e.g., `Daft Punk`) → tapping navigates to **Screen 3: Artist Detail**.
       - Album Title (`22 sp` Bold, `-0.4` tracking, `26 sp` line-height, `textPrimary`, e.g., `Discovery`).
       - Metadata (`12 sp` Regular `textSecondary`, `mt: 2`): `<Year> · <N> Songs · <Total Duration> · <Format>` (e.g., `2001 · 14 Songs · 24-bit FLAC`).
       - Action Pills (`mt: 8, gap: 8`):
         - **`Shuffle`** (`apple-blue-2026`, `h: 30, px: 12`, `shuffle` `15 dp` + white label).
         - **`Play All`** (`m3-chip`, `h: 30, px: 11`, `play_arrow` `15 dp` + label).
2. **Main Tracklist** (`px: 14, pt: 10, pb: 8`, `gap: 6`):
   - Supports multi-disc grouping (`DISC 1`, `DISC 2` uppercase `11 sp` eyebrows only when `discNumber > 1` exists).
   - **Numbered Track Row Cards** (`radius: 14, px: 14, py: 11`):
     - Default: `row-card` (`cardBg`, `1px cardBorder`), leading two-digit track number (`01`..`14`, `w: 20`, `13 sp` SemiBold tabular `textSecondary`), song title (`15 sp` SemiBold `textPrimary`, `gap: 12`), trailing duration (`5:20`, `12 sp` Medium tabular `textSecondary`).
     - Active Playing Row: `row-card-selected` (`apple-blue-2026` gradient), leading white `equalizer` (`18 dp`, `w: 20`), white `15 sp` SemiBold title, white `12 sp` SemiBold tabular duration.
   - Optional Album Footer (`py: 12`, centered): `<N> Songs · <Total Runtime> · <Format Summary>` (`11 sp` Medium `textSecondary`).

### Interactive Flows
- Tap any track → loads entire album in track order into playback queue and starts playing that track.
- Long-press track → `Play Next`, `Add to Up Next`, `Add to Playlist`.

---

## Screen 13 — Playlist Detail *(Inferred Drill-Down)*
- **Design Heritage**: Combines `03_artist_detail` hero header + `08_playlists` icon identity + `07_up_next_queue` drag-handle track rows.
- **Route**: `/playlists/:playlistId` (reachable from Playlists Tab and Search Results)
- **Canvas**: Standard (`bgCanvas` + ambient mesh)
- **Persistent Chrome**: Expanded Top Bar + Floating Mini-Player + Bottom Nav Bar

### Layout & Widget Hierarchy
1. **Expanded Top App Bar** (`px: 12, pt: 6, pb: 12`):
   - **Row 1 (`mb: 10`)**: Left: `40 × 40` Back button + `Playlists` (`14 sp` SemiBold `textSecondary`). Right: Quick Theme pill + `Now Playing` pill.
   - **Hero Playlist Header (`px: 8, gap: 14`)**:
     - Left: `88 × 88` rounded-[16px] playlist tile (2×2 mini artwork mosaic if playlist tracks have covers, or matching `Playlist.kind` gradient swatch + `34 dp` white Material icon).
     - Right (`Expanded`):
       - Playlist Kind Eyebrow (`12 sp` SemiBold `#058CF5`, `tracking: 0.2`): `On-The-Go` / `Smart Playlist` / `Local Playlist` / `.m3u8 Playlist`.
       - Playlist Name (`22 sp` Bold, `-0.4` tracking, `textPrimary`, e.g., `Late Night Synth`).
       - Metadata (`12 sp` Regular `textSecondary`, `mt: 2`): `<N> Songs · <Total Duration>` (e.g., `18 Songs · 1 hr 12 mins`).
       - Action Pills (`mt: 8, gap: 8`, `Wrap`):
         - **`Shuffle`** (`apple-blue-2026`, `h: 30, px: 12`, `shuffle` `15 dp`).
         - **`Play All`** (`m3-chip`, `h: 30, px: 11`, `play_arrow` `15 dp`).
         - **Contextual 3rd Pill** (for editable `custom` and `onTheGo` playlists only): **`+ Add`** (`m3-chip`, `h: 30, px: 10`, `add` `15 dp`) or **`Edit`** (`m3-chip`, toggles reorder/remove mode).
2. **Main Track List** (`px: 14, pt: 10, pb: 8`, `gap: 6`):
   - **Track Row Cards** (`radius: 14, px: 12, py: 10`):
     - Default: `row-card` with `38 × 38` (`radius: 10`) artwork or artist-initial tile, Track Title (`14 sp` SemiBold `textPrimary`), `Artist · Album` (`12 sp` Regular `textSecondary`), and trailing duration (`4:58`, `12 sp` Medium tabular).
     - Active Playing Row: `row-card-selected` (`apple-blue-2026` gradient), white `equalizer` badge inside leading tile, white title & metadata.
     - In **Edit Mode** (for `custom` & `onTheGo` playlists): Trailing duration replaced by `drag_handle` (`20 dp`) + swipe-to-remove red/subtle delete action.
   - **Empty Playlist State**: Centered `surface-card` (`p: 20, radius: 18`) with `queue_music` icon, `"No songs in this playlist yet"`, and **`Add Songs`** `apple-blue-2026` CTA button opening a multi-select song picker modal.

### Interactive Flows
- Tap any track → loads playlist into queue and begins playing at selected track.
- Tap `+ Add` (on custom/On-The-Go) → opens local track multi-select sheet (with search bar) to append songs and persist immediately to SQLite.
- Smart playlists (`Top 25 Most Played`, `Recently Added`) and `.m3u8` playlists are read-only (no drag reorder or delete-track actions, though users can duplicate them into a custom playlist via overflow menu).

---

## Cross-Screen QA Checklist for Implementers

- [ ] Both **Daylight** (`#F4F6FA` canvas / `#FFFFFF` cards) and **Smoked Charcoal** (`#111111` / `#0E0F13` canvas / `#1C1D22` cards) render crisply on all 13 screens with smooth `220ms` transitions.
- [ ] Top-bar quick `Charcoal / Daylight` toggle pill stays 100% synced with Settings Hub `Theme Mode` segmented selector (`Light` / `Charcoal` / `System`).
- [ ] Every occurrence of brand/version copy says **`PocketPod`** / **`PocketPod · v1.0`** (zero legacy `"iPod Music · v2.6"` strings).
- [ ] Equalizer renders **5 real hardware bands** (`60Hz`, `230Hz`, `910Hz`, `3.6kHz`, `14kHz`) and **7 presets** (`Flat`, `Rock`, `Acoustic`, `Bass Boost`, `Jazz`, `Vocal`, `Electronic`) with zero fake preamp slider.
- [ ] Settings Hub **omits Shake to Shuffle completely** and includes **Demo Library** toggle + **Theme Mode** selector + **Seek Step Interval** (`5s / 10s / 15s / 30s`).
- [ ] Audio-only v1: zero Podcasts, Audiobooks, Compilations, Video, or Genius references anywhere.
- [ ] Real system `SafeArea` insets used everywhere (no hardcoded mock Android status bar, punch-hole camera, or fake gesture pill).
