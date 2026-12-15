# PocketPod — Design System Specification

> **Source of Truth**: Extracted directly from all 22 canonical `2026` Google Stitch screens (`projects/12175543476327760848`, 11 Daylight Light Mode + 11 Smoked Charcoal Dark Mode). The retired `iPod Classic iOS 1–4` node (`node_5394883899162641955`) is strictly excluded.
> **Design Philosophy**: **Classic iPod Clarity meets Modern 2026 Material 3**. Crisp, distraction-free local music browsing, tactile high-contrast cards, subtle ambient mesh lighting, glassmorphic chrome, and signature **Apple Blue 2026** selection gradients — paired with instant **Daylight** / **Smoked Charcoal** theming.
> **Target Platform**: Flutter (Android-first Material 3 edge-to-edge, iOS-ready). Reference design frame: `390 × 844 dp`.

---

## 1. Brand & Scope Rules (v1.0)

1. **Brand Identity**: `PocketPod` — all version/branding copy reads **`PocketPod · v1.0`** (replacing Stitch prototype `"iPod Music · v2.6"` labels).
2. **Audio-Only Focus**: Local music library only (`Playlists`, `Artists`, `Songs`, `Albums`, `Search`, `Now Playing`, `Up Next`, `Settings`, `Watched Folders`, `Equalizer`). No Podcasts, Audiobooks, Compilations, Video, or Genius features.
3. **Real Hardware DSP**: Equalizer uses a genuine **5-band hardware equalizer** (`60Hz`, `230Hz`, `910Hz`, `3.6kHz`, `14kHz`) rather than simulated 10-band controls.
4. **Settings Scope**: **Shake to Shuffle is omitted**. Settings Hub provides **Demo Library** (under Library & Storage) and **Theme Mode** (`Light` / `Charcoal` / `System`, under Appearance) synced with the top-bar quick theme chip.

---

## 2. Color System

### 2.1 Signature Brand & Semantic Accents (Theme-Invariant)

| Token Name | CSS / Hex Value | Flutter `Color` | Usage |
| :--- | :--- | :--- | :--- |
| `brandBlueStart` | `#058CF5` | `Color(0xFF058CF5)` | Primary gradient start, active shuffle/repeat icons, active EQ curve stroke, eyebrow accent (`Daft Punk`), output device icon |
| `brandBlueEnd` | `#015DE6` | `Color(0xFF015DE6)` | Primary gradient end, Daylight active nav pill icon, Daylight search accent / "Cancel" / "See all" / active A–Z rail letter |
| `brandBlueDeep` | `#003FA3` | `Color(0xFF003FA3)` | Deep cobalt avatar gradient end (Radiohead swatch) |
| `brandBlueLight` | `#60A5FA` | `Color(0xFF60A5FA)` | Charcoal active nav pill icon, Charcoal badge text (`42.6 GB`, `Internal`, `10s / 10s`) |
| `brandBlueSoft` | `#93C5FD` | `Color(0xFF93C5FD)` | Chrome highlight stop in artwork / reflective accents |
| `pureWhite` | `#FFFFFF` | `Color(0xFFFFFFFF)` | Text & icons on `apple-blue-2026` surfaces, switch knobs, Daylight cards |
| `whiteSubtle` | `rgba(255, 255, 255, 0.85)` | `Color(0xD9FFFFFF)` | Secondary metadata text on selected blue cards |
| `whiteBright` | `rgba(255, 255, 255, 0.95)` | `Color(0xF2FFFFFF)` | Trailing chevrons & durations on selected blue cards |
| `whiteGlass20` | `rgba(255, 255, 255, 0.20)` | `Color(0x33FFFFFF)` | Avatar container / `24-BIT` chip / `Play` pill fill inside selected blue cards |
| `whiteGlass30` | `rgba(255, 255, 255, 0.30)` | `Color(0x4DFFFFFF)` | Border on avatar container inside selected blue cards |
| `badgeOverlayDark` | `rgba(0, 0, 0, 0.55)` | `Color(0x8C000000)` | Floating `24-BIT` hi-res pill over album artwork |

#### Signature Primary Gradient (`apple-blue-2026`)
```dart
const LinearGradient kPocketPodBlueGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight, // 135deg
  colors: [Color(0xFF058CF5), Color(0xFF015DE6)],
);
```
- **Horizontal Scrubber / Slider Fill Gradient** (`90deg`): `#058CF5` (0%) → `#015DE6` (100%)
- **Vertical EQ Fader Fill Gradient** (`180deg`, top to bottom): `#058CF5` (0%) → `#015DE6` (100%)
- **EQ Curve Area Fill Gradient** (`180deg`, top to bottom): `rgba(5, 140, 245, 0.22)` (`0x38058CF5`) → `rgba(1, 93, 230, 0.02)` (`0x05015DE6`)

---

### 2.2 Theme Palette Matrix — Daylight (Light) vs. Smoked Charcoal (Dark)

| Semantic Token | CSS Variable | Daylight (Light Mode) | Flutter Light | Smoked Charcoal (Dark Mode) | Flutter Dark | Usage |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Canvas & Ambient Background** | | | | | | |
| `bgCanvas` | `--bg-canvas` | `#F4F6FA` | `Color(0xFFF4F6FA)` | `#111111` | `Color(0xFF111111)` | Primary scaffold background (Library, Settings, EQ, Search) |
| `bgCanvasImmersive` | `--bg-canvas` (Player/Queue) | `#F4F6FA` | `Color(0xFFF4F6FA)` | `#0E0F13` | `Color(0xFF0E0F13)` | Deep obsidian-charcoal stage for Now Playing & Up Next Queue |
| `bgMeshPrimary` | `--bg-mesh-1` | `rgba(5, 140, 245, 0.11)` | `Color(0x1C058CF5)` | `rgba(5, 140, 245, 0.16)` | `Color(0x29058CF5)` | Top-left ambient radial glow (`12% 6%`, radius `44%`). Now Playing: `0.14` light / `0.22` dark (`50% 24%`, `55%`). EQ dark: `0.18`. Queue dark: `0.20`. |
| `bgMeshSecondary` | `--bg-mesh-2` | `rgba(109, 132, 162, 0.14)` | `Color(0x246D84A2)` | `rgba(58, 58, 58, 0.30)` | `Color(0x4D3A3A3A)` | Top-right ambient radial glow (`88% 18%`, radius `46%`). Now Playing / Queue: `0.18` light / `0.35` dark (`85% 8%`, `45%`). |
| **Top App Bar & Chrome** | | | | | | |
| `topBarBg` | `--topbar-bg` | `rgba(244, 246, 250, 0.88)` | `Color(0xE0F4F6FA)` | `rgba(22, 23, 27, 0.90)` | `Color(0xE616171B)` | Frosted top app bar (`blur: 18px`). Immersive screens (Now Playing / Queue): `rgba(18, 19, 24, 0.85..0.88)` (`0xD9121318` / `0xE0121318`). |
| `topBarBorder` | `--topbar-border` | `rgba(45, 68, 99, 0.10)` | `Color(0x1A2D4463)` | `rgba(255, 255, 255, 0.08)` | `Color(0x14FFFFFF)` | `1px` bottom hairline divider on top bar & top hairline on bottom dock |
| `statusText` | `--status-text` | `#111827` | `Color(0xFF111827)` | `#F8FAFC` | `Color(0xFFF8FAFC)` | System status bar icon brightness (`Brightness.dark` on light, `Brightness.light` on dark) |
| **Cards, Surfaces & Borders** | | | | | | |
| `cardBg` | `--card-bg` | `#FFFFFF` | `Color(0xFFFFFFFF)` | `#1C1D22` | `Color(0xFF1C1D22)` | Standard row cards, grouped settings cards, album cards, EQ card (`#1B1C22` on Up Next Queue) |
| `cardHover` | `--card-hover` | `#F8FAFC` | `Color(0xFFF8FAFC)` | `#25272E` | `Color(0xFF25272E)` | Card pressed/hovered surface (`#252730` on Queue) |
| `cardBorder` | `--card-border` | `rgba(45, 68, 99, 0.08)` | `Color(0x142D4463)` | `rgba(255, 255, 255, 0.07)` | `Color(0x12FFFFFF)` | `1px` card outline, mini-player outline, A–Z rail outline |
| `rowDivider` | `--row-divider` | `rgba(45, 68, 99, 0.07)` | `Color(0x122D4463)` | `rgba(255, 255, 255, 0.06)` | `Color(0x0FFFFFFF)` | `1px` internal divider between rows inside grouped cards (Songs, Search, Settings) |
| **Typography & Icons** | | | | | | |
| `textPrimary` | `--text-primary` | `#111827` | `Color(0xFF111827)` | `#F8FAFC` | `Color(0xFFF8FAFC)` | Headings, track/artist/album/playlist titles, primary icons |
| `textSecondary` | `--text-secondary` | `#526075` | `Color(0xFF526075)` | `#94A3B8` | `Color(0xFF94A3B8)` | Subtitles, durations, inactive nav labels/icons, chevrons, helper captions |
| `sectionLabel` | `--section-text` | `#475569` | `Color(0xFF475569)` | `#94A3B8` | `Color(0xFF94A3B8)` | Uppercase section headers (`A`, `D`, `TOP RESULT`, `ALBUMS`, `SONGS`) |
| **Chips, Badges & Controls** | | | | | | |
| `chipBg` | `--chip-bg` | `#E5ECF6` | `Color(0xFFE5ECF6)` | `#2A2C34` | `Color(0xFF2A2C34)` | Standard `m3-chip` buttons (Theme pill, Settings circle, Sort, Shuffle, Play All, Reset, Mini-player buttons) |
| `chipBgImmersive` | `--chip-bg` (Player/Queue) | `#E5ECF6` | `Color(0xFFE5ECF6)` | `rgba(255, 255, 255, 0.10)` | `Color(0x1AFFFFFF)` | Translucent glass chips on Now Playing & Up Next Queue in Charcoal mode |
| `chipText` | `--chip-text` | `#1E3A5F` | `Color(0xFF1E3A5F)` | `#E2E8F0` | `Color(0xFFE2E8F0)` | Foreground label & icon color inside `m3-chip` |
| `themeDotColor` | `#theme-dot` | `#3A3A3A` | `Color(0xFF3A3A3A)` | `#F8FAFC` | `Color(0xFFF8FAFC)` | Preview dot inside top-bar quick theme toggle pill (`Charcoal` dot in light; `Daylight` dot in dark) |
| `badgeBg` | `--badge-bg` | `#EFF6FF` | `Color(0xFFEFF6FF)` | `rgba(5, 140, 245, 0.20)` | `Color(0x33058CF5)` | Info badge pills (`42.6 GB`, `Internal`, `10s / 10s`) |
| `badgeText` | `--badge-text` | `#015DE6` | `Color(0xFF015DE6)` | `#60A5FA` | `Color(0xFF60A5FA)` | Text inside info badge pills |
| `sdBadgeBg` | `--sd-badge-bg` | `#F1F5F9` | `Color(0xFFF1F5F9)` | `#2A2C34` | `Color(0xFF2A2C34)` | Neutral storage badge (`SD Card` / `USB`) |
| `sdBadgeText` | `--sd-badge-text` | `#334155` | `Color(0xFF334155)` | `#CBD5E1` | `Color(0xFFCBD5E1)` | Text inside neutral storage badge |
| `toggleOff` | `--toggle-off` | `#CBD5E1` | `Color(0xFFCBD5E1)` | `#3F424E` | `Color(0xFF3F424E)` | Off-state track for `PocketPodSwitch` (`ios-switch`) |
| **Sliders, Transport & EQ** | | | | | | |
| `sliderTrackBg` | `--track-bg` | `rgba(45, 68, 99, 0.15)` | `Color(0x262D4463)` | `rgba(255, 255, 255, 0.16)` | `Color(0x29FFFFFF)` | Unfilled scrubber, volume, and EQ slider track (`0.14` on EQ) |
| `transportBtnBg` | `--control-bg` | `rgba(45, 68, 99, 0.08)` | `Color(0x142D4463)` | `rgba(255, 255, 255, 0.09)` | `Color(0x17FFFFFF)` | Circular Seek `-10s` / `+10s` buttons on Now Playing |
| `transportBtnHover` | `--control-hover` | `rgba(45, 68, 99, 0.14)` | `Color(0x242D4463)` | `rgba(255, 255, 255, 0.16)` | `Color(0x29FFFFFF)` | Pressed state of circular transport buttons |
| `eqGridLine` | `--grid-line` | `rgba(45, 68, 99, 0.09)` | `Color(0x172D4463)` | `rgba(255, 255, 255, 0.08)` | `Color(0x14FFFFFF)` | Dashed `+max`/`-max` and solid `0 dB` reference lines in EQ card |
| **Search & A–Z Rail** | | | | | | |
| `searchBg` | `--search-bg` | `rgba(255, 255, 255, 0.92)` | `Color(0xEBFFFFFF)` | `rgba(30, 32, 38, 0.92)` | `Color(0xEB1E2026)` | Inline search bar fill (`0.95` opacity when active on Search Results) |
| `searchBorder` | `--search-border` | `rgba(45, 68, 99, 0.12)` | `Color(0x1F2D4463)` | `rgba(255, 255, 255, 0.10)` | `Color(0x1AFFFFFF)` | Unfocused search pill `1px` border |
| `searchBorderFocused` | `--search-border` (Search) | `rgba(5, 140, 245, 0.35)` | `Color(0x59058CF5)` | `rgba(5, 140, 245, 0.45)` | `Color(0x73058CF5)` | Active/focused search pill `1.5px` border |
| `azRailBg` | `--rail-bg` | `rgba(255, 255, 255, 0.78)` | `Color(0xC7FFFFFF)` | `rgba(28, 29, 34, 0.80)` | `Color(0xCC1C1D22)` | Frosted A–Z alphabetical index rail (`blur: 12px`) |
| `azRailText` | `--rail-text` | `#475569` | `Color(0xFF475569)` | `#94A3B8` | `Color(0xFF94A3B8)` | Inactive letters on A–Z scrubber rail (active letter: `#015DE6` light / `#60A5FA` dark) |
| **Mini-Player & Bottom Navigation** | | | | | | |
| `miniPlayerBg` | `--mini-bg` | `rgba(255, 255, 255, 0.94)` | `Color(0xF0FFFFFF)` | `rgba(30, 32, 38, 0.94)` | `Color(0xF01E2026)` | Floating mini-player pill (`blur: 20px`) |
| `bottomDockBg` | `--bar-bg` | `rgba(255, 255, 255, 0.94)` | `Color(0xF0FFFFFF)` | `rgba(24, 25, 31, 0.94)` | `Color(0xF018191F)` | Bottom action dock on Up Next Queue (`blur: 20px`) |
| `navBg` | `--nav-bg` | `#FFFFFF` | `Color(0xFFFFFFFF)` | `#18191E` | `Color(0xFF18191E)` | Material 3 bottom navigation bar background |
| `navBorder` | `--nav-border` | `rgba(45, 68, 99, 0.10)` | `Color(0x1A2D4463)` | `rgba(255, 255, 255, 0.08)` | `Color(0x14FFFFFF)` | `1px` top divider on bottom navigation bar |
| `navPillBg` | `--nav-pill` | `#DBEAFE` | `Color(0xFFDBEAFE)` | `rgba(5, 140, 245, 0.22)` | `Color(0x38058CF5)` | Active tab indicator pill (`56 × 28 dp`) |
| `navPillText` | `--nav-pill-text` | `#015DE6` | `Color(0xFF015DE6)` | `#60A5FA` | `Color(0xFF60A5FA)` | Active tab icon color inside indicator pill |
| `gestureBar` | `--gesture-bar` | `rgba(17, 24, 39, 0.30)` | `Color(0x4D111827)` | `rgba(255, 255, 255, 0.34)` | `Color(0x57FFFFFF)` | System gesture pill / modal drag handle |

---

### 2.3 Avatar, Icon Tile & Placeholder Artwork Gradient Swatches

Used consistently for artist initials, playlist icon tiles, folder icons, settings icon badges, and fallback album covers when embedded artwork is absent:

| Swatch Name | Gradient Stops (`135deg`, Top-Left → Bottom-Right) | Flutter Colors | Typical Assignment |
| :--- | :--- | :--- | :--- |
| **Apple Blue** | `#058CF5` → `#015DE6` | `[Color(0xFF058CF5), Color(0xFF015DE6)]` | Active/primary items, Internal Music folder, Watched Folders, Seek Interval, Top 25 Most Played |
| **Steel Blue** | `#6D84A2` → `#2D4463` | `[Color(0xFF6D84A2), Color(0xFF2D4463)]` | SD Card folder, USB Auto-Scan, Sound Check, Recently Added, Air (`AI`) |
| **Deep Slate** | `#4D6687` → `#1A293D` | `[Color(0xFF4D6687), Color(0xFF1A293D)]` | Downloads folder, Equalizer icon, Roadtrip Lossless, Phoenix (`PH`) |
| **Smoked Charcoal** | `#3A3A3A` → `#111111` | `[Color(0xFF3A3A3A), Color(0xFF111111)]` | Gapless Playback, Live Sets folder, Late Night Synth, Justice (`JU`) |
| **Zinc Graphite** | `#52525B` → `#18181B` | `[Color(0xFF52525B), Color(0xFF18181B)]` | Appearance icon, Acoustic Mornings, The Strokes (`TS`) |
| **Deep Cobalt** | `#058CF5` → `#003FA3` | `[Color(0xFF058CF5), Color(0xFF003FA3)]` | Secondary blue contrast swatch (Radiohead in Queue) |
| **Discovery Midnight** | `#0B132B` → `#1C2541` (48%) → `#058CF5` | `[Color(0xFF0B132B), Color(0xFF1C2541), Color(0xFF058CF5)]` | Default showcase artwork palette |

> **Deterministic Hash Assignment**: For real local artists/albums without embedded cover art, hash `artist.toLowerCase()` modulo the 6 primary swatches above so every artist/playlist keeps a stable, cohesive metallic-blue/charcoal identity.

---

## 3. Typography Scale

- **Primary Font Family**: `Inter` (loaded via `google_fonts: GoogleFonts.interTextTheme(...)`), fallback `Roboto`, system sans-serif.
- **Weights Used**: `400` (Regular), `500` (Medium), `600` (SemiBold), `700` (Bold).
- **Tabular Numerals**: Apply `fontFeatures: [FontFeature.tabularFigures()]` on **all** timestamps (`2:14`, `-2:44`, `4:58`), track indices (`01`..`99`), counts (`1,428 Tracks`, `486 tracks`, `3 of 14`), and dB/frequency labels (`+12 dB`, `0 dB`, `-12 dB`, `60Hz`).

| Role | Size | Weight | Line Height | Letter Spacing | Tabular | Usage Examples |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `displayTitle` | `26 sp` | `700` (Bold) | `30 sp` (`1.15`) | `-0.5 px` | No | Top-level page titles (`Artists`, `Playlists`, `Albums`, `Songs`, `Settings`, `Watched Folders`, `Equalizer`, `Up Next`) |
| `detailTitle` | `22 sp` | `700` (Bold) | `26 sp` (`1.18`) | `-0.4 px` | No | Now Playing track title (`Digital Love`), Artist/Album/Playlist Detail header H1 (`Discovery`) |
| `cardTitleLarge` | `16 sp` | `600` (SemiBold) | `20 sp` (`1.25`) | `-0.1 px` | No | Artist list rows, Playlist list rows, Scan summary total (`1,428 Tracks` uses `700`), Active queue card title (`700`) |
| `trackRowTitle` | `15 sp` | `600` (SemiBold) | `19 sp` (`1.27`) | `0 px` | No | Detail tracklist song titles (`One More Time`), Watched folder paths (`/Internal/Music`), Top Search Result title (`700`) |
| `bodyMedium` | `14 sp` | `600` (SemiBold) | `18 sp` (`1.29`) | `0 px` | No | Mini-player title, Song A–Z rows (`700` when selected), Queue rows, Settings row titles, Album grid titles (`700`), EQ preset titles, Back-nav breadcrumb (`Music`, `Settings`), Now Playing artist/album subtitle (`400`) |
| `resultRowTitle` | `13.5 sp` | `600` (SemiBold) | `17 sp` (`1.26`) | `0 px` | No | Search results album/song/playlist row titles |
| `inputBody` | `13 sp` | `500` / `600` | `17 sp` (`1.31`) | `0 px` | Yes (indices) | Search input text (`500` Songs, `600` Global Search), Cancel button (`600`), Detail track numbers (`01`, `600`) |
| `captionMeta` | `12 sp` | `400` / `500` / `600` | `16 sp` (`1.33`) | `0 px` (`+0.2px` eyebrow) | Yes (times) | Row subtitles (`3 Albums · 38 Songs`), track durations (`5:20`), top-bar chip labels (`Charcoal`, `Now Playing`), header subtitle (`PocketPod · v1.0`), Now Playing `3 of 14` |
| `subCaption` | `11.5 sp` | `400` | `15 sp` (`1.30`) | `0 px` | No | Search result secondary metadata (`Daft Punk · 2001 · 14 Songs`) |
| `microLabel` | `11 sp` | `500` / `600` / `700` | `14 sp` (`1.27`) | `+0.5–0.6 px` (uppercase) | Yes (badges) | Bottom nav labels (`500` inactive, `600` active), Mini-player subtitle (`400`), Settings descriptions (`400`), uppercase section headers (`700`, tracking `+0.6px`), scope filter chips (`600`), storage/seek badges (`600`) |
| `tinyBadge` | `10 sp` | `600` / `700` | `12 sp` (`1.20`) | `+0.3–0.6 px` | Yes | Now Playing format tag (`24-BIT · FLAC`), Active Queue `NOW PLAYING` eyebrow (`700`), EQ dB axis & frequency labels (`60Hz`..`14kHz`), Folder storage pills (`Internal`, `SD Card`) |
| `microTag` | `9 sp` | `700` (Bold) | `10 sp` (`1.11`) | `+0.3 px` | No | `24-BIT` / `FLAC` hi-res pill badges, A–Z scrubber rail letters |

---

## 4. Spacing, Elevation, Radii & Motion

### 4.1 Spacing Scale
| Token | Value | Primary Usage |
| :--- | :--- | :--- |
| `space2` | `2 dp` | Tight metadata line spacing (`mt-[2px]`) |
| `space4` | `4 dp` | Icon-to-label gap inside pills, compact section header inset |
| `space6` | `6 dp` | Header button gaps, tight vertical list gaps (Detail tracklist, Search sections, Songs sections) |
| `space8` | `8 dp` | Standard list item gap (Artists, Playlists, Queue, EQ presets), mini-player bottom margin |
| `space10` | `10 dp` | Mini-player internal gap, Top bar bottom margin, Main list top padding |
| `space12` | `12 dp` | Top bar horizontal padding, Album grid gutter, Card internal icon-to-text gap, Queue card padding |
| `space14` | `14 dp` | Main scrollable list horizontal padding (`px-[14px]`), Card horizontal padding, Section gap (Settings/EQ) |
| `space16` | `16 dp` | Detail/Settings/Queue/Watched Folders main horizontal padding (`px-[16px]`), major section spacing |
| `space26` | `26 dp` | Now Playing stage horizontal breathing room (`px-[26px]`) |

### 4.2 Border Radii
| Token | Radius | Usage |
| :--- | :--- | :--- |
| `radiusXs` | `4 dp` | Inline `24-BIT` tag in Songs/Search rows |
| `radiusSm` | `8 dp` | `34 × 34` search result artwork/icon thumbnails |
| `radiusMd` | `10 dp` | `40 × 40` mini-player art tile, `40 × 40` queue avatar tile, `34 × 34` settings icon badge |
| `radiusLg` | `12 dp` | `44 × 44` artist/playlist avatar tile, `40 × 40` folder icon tile, album cover inside grid card |
| `radiusCardSm` | `14 dp` | Detail tracklist rows, EQ preset buttons |
| `radiusCardMd` | `15 dp` | Up Next queue track rows |
| `radiusCard` | `16 dp` | Primary list cards (Artists, Playlists, Folders), grouped Settings/Songs/Search cards, Top Result card, Detail `88 × 88` artwork |
| `radiusCardLg` | `18 dp` | Floating mini-player bar, Album grid cards, Active Queue card, Scan Summary card, EQ Graph card |
| `radiusArtLg` | `20 dp` | Now Playing hero artwork (`264 × 264`) and its reflection |
| `radiusFull` | `9999 dp` | All chips, pills, circular buttons, switches, search bars, sliders, nav indicator pill, A–Z rail |

### 4.3 Shadows, Blur & Specular Highlights

| Surface | Daylight Shadow | Smoked Charcoal Shadow | Backdrop Blur |
| :--- | :--- | :--- | :--- |
| **Top App Bar** | None (1px `--topbar-border` bottom) | None (1px `--topbar-border` bottom) | `sigmaX/Y: 18` |
| **Standard Surface Card** | `BoxShadow(color: Color(0x0A0F172A), blurRadius: 8, offset: Offset(0, 2))` | Subtle or `0x080F172A` + `1px` `cardBorder` | None |
| **Apple Blue Pill / CTA** | `BoxShadow(color: Color(0x6B015DE6), blurRadius: 16, spreadRadius: -4, offset: Offset(0, 6))` + top inner specular `1px rgba(255,255,255,0.35)` | Same | None |
| **Apple Blue Selected Row** | `BoxShadow(color: Color(0x73015DE6), blurRadius: 20, spreadRadius: -6, offset: Offset(0, 8))` + `1px rgba(255,255,255,0.24)` border | Same | None |
| **Now Playing Play Button** | `BoxShadow(color: Color(0x80015DE6), blurRadius: 24, spreadRadius: -4, offset: Offset(0, 10))` + top inner specular `rgba(255,255,255,0.42)` | Same | None |
| **Now Playing Album Art** | `BoxShadow(color: Color(0x470F172A), blurRadius: 42, spreadRadius: -12, offset: Offset(0, 22))` + `1px rgba(15,23,42,0.08)` | `BoxShadow(color: Color(0xBF000000), blurRadius: 48, spreadRadius: -12, offset: Offset(0, 24))` + `1px rgba(255,255,255,0.10)` | None |
| **Floating Mini-Player** | `BoxShadow(color: Color(0x29000000), blurRadius: 24, spreadRadius: -6, offset: Offset(0, 8))` | Same | `sigmaX/Y: 20` |
| **Tactile Scrubber / EQ Thumb** | Radial gradient (`center: (-0.3, -0.4)`): `#FFFFFF` (0%) → `#E2E8F0` (65%) → `#CBD5E1` (100%); shadow `rgba(0,0,0,0.45) blur 6 offset (0,2)` (EQ: `0.36`) | Same | None |
| **Switch Knob (`22 × 22`)** | `BoxShadow(color: Color(0x47000000), blurRadius: 4, offset: Offset(0, 1))` | Same | None |
| **A–Z Index Rail** | `1px cardBorder` | `1px cardBorder` | `sigmaX/Y: 12` |

### 4.4 Motion & Tactile Feedback
- **Theme Crossfade**: `220 ms`, `Curves.easeInOut` (canvas background, surfaces, text).
- **Chip / Pill Press**: Scale down to `0.96` (`0.95` for Play/Pause hero button, `0.94` for Seek `-10s/+10s`, `0.98` for Album cards), `120 ms` `Curves.easeOut`.
- **Switch Toggle**: `180 ms` `Curves.easeInOut` sliding knob + gradient track crossfade.
- **Row Selection**: `150 ms` `Curves.easeOut` background/elevation transition.

---

## 5. Chrome & Persistent Shell Anatomy

### 5.1 Edge-to-Edge Canvas Background (`PocketPodScaffold`)
Every screen renders inside an edge-to-edge full-screen `Stack` / `DecoratedBox` with:
1. Solid base color (`bgCanvas`, or `bgCanvasImmersive` on Now Playing & Up Next).
2. Two soft `RadialGradient` ambient blobs (`bgMeshPrimary` top-left `Alignment(-0.76, -0.88)` radius `0.44` and `bgMeshSecondary` top-right `Alignment(0.76, -0.64)` radius `0.46`; centered higher behind album art on Now Playing: `Alignment(0.0, -0.52)` radius `0.55` and `Alignment(0.70, -0.84)` radius `0.45`).
3. Native Android/iOS status bar & gesture nav insets respected via `SafeArea` (do **not** hardcode the Stitch mock status bar / punch-hole camera or fake gesture bar — use real `SystemUiOverlayStyle` with transparent status & navigation bars and real `MediaQuery.padding`).

### 5.2 Frosted Top App Bar (`PocketPodTopBar`)
- **Surface**: `BackdropFilter(sigma: 18)` + `topBarBg` + `1px` bottom `topBarBorder`.
- **Padding**: `EdgeInsets.fromLTRB(12, 6 + topSafeArea, 12, 12)` (`pb: 10` when search bar is embedded; `h: 56` single-row compact bar on Now Playing).
- **Row 1 — Utility Bar (`mb: 8`, `mb: 10` on Detail)**:
  - **Left slot**:
    - On **Root Library Tabs** (`Playlists`, `Artists`, `Songs`, `Albums`): `36 × 36 dp` circular `m3-chip` Settings button (`Icons.settings_outlined`, `19 dp`), plus an optional `36 × 36 dp` circular `m3-chip` Search button (`Icons.search`, `19 dp`, gap `6 dp`) so global search is 1 tap from any tab. *(Note: Stitch's `Artists` screen had a prototype `"← Music"` back button; PocketPod unifies all 4 root tabs with the circular Settings + Search utility buttons.)*
    - On **Drill-Down / Utility Screens** (`Artist Detail`, `Album Detail`, `Playlist Detail`, `Settings`, `Watched Folders`, `Equalizer`, `Up Next`, `Now Playing`): `40 × 40 dp` circular icon button (`Icons.arrow_back`, `22 dp`) + `14 sp` SemiBold parent breadcrumb label (`textSecondary`, e.g., `Artists`, `Library`, `Settings`, `Now Playing`), gap `4 dp`. On `Search Results`: pill chip (`h: 34`, `pl: 8, pr: 12`) with `chevron_left` (`18 dp`) + `Library` (`12 sp` SemiBold).
  - **Right slot** (gap `6 dp` / `8 dp`):
    - **Quick Theme Pill (`m3-chip`)**: `h: 32 dp` (`30 dp` on Now Playing / Up Next), `px: 11 dp`, `radiusFull`. Leading `8 × 8 dp` (`7 × 7 dp` compact) circular indicator dot (`#3A3A3A` in Light mode with label `Charcoal`; `#F8FAFC` in Dark mode with label `Daylight`), `gap: 5 dp`, `12 sp` SemiBold. Tapping toggles immediately between Light and Charcoal and persists to `AppSettings.themePreference`.
    - **Context Action Pill** (screen-dependent):
      - Library, Detail, Settings, Search: **`Now Playing` pill** (`apple-blue-2026`, `h: 34 dp`, `px: 12 dp`, `radiusFull`, `12 sp` SemiBold white, leading `equalizer` `15 dp`, trailing `chevron_right` `16 dp`). Shown whenever a track is loaded/playing (or dimmed/hidden if queue is empty).
      - Now Playing: `36 × 36 dp` circular `queue_music` button (`20 dp`) opening Up Next.
      - Watched Folders: **`Add Folder` pill** (`apple-blue-2026`, `h: 34 dp`, `px: 12 dp`, leading `create_new_folder` `16 dp`).
      - Equalizer: **Master EQ `PocketPodSwitch`** (`46 × 26 dp`, `gap: 8 dp`).
      - Up Next Queue: **`Clear` chip** (`m3-chip`, `h: 30 dp`, `px: 11 dp`, leading `clear_all` `15 dp`).
- **Row 2 — Page Title Row (`px: 6..8 dp`)**:
  - Left: `displayTitle` (`26 sp` Bold, `-0.5` tracking).
  - Right: Contextual count/meta (`7 Artists · FLAC`, `PocketPod · v1.0`, `6 Queued · 24 mins`, `Electronic · Active`) OR compact `30 dp` action chip (`+ New` on Playlists, `Sort A–Z` on Albums, `Shuffle All` on Songs).

### 5.3 Floating Mini-Player Bar (`PocketPodMiniPlayer`)
Visible on all Library tabs, Detail screens, and Search Results whenever `currentTrack != null` (hidden on Now Playing, Up Next, Settings, Watched Folders, Equalizer):
- **Outer Margin**: `EdgeInsets.fromLTRB(14, 0, 14, 8)` above the Bottom Navigation Bar.
- **Container**: `RoundedRectangleBorder(radius: 18)`, `BackdropFilter(sigma: 20)`, `miniPlayerBg`, `1px cardBorder`, shadow `0 8px 24px -6px rgba(0,0,0,0.16)`.
- **Padding**: `EdgeInsets.symmetric(horizontal: 12, vertical: 8)` — total height `~56 dp`.
- **Optional Hairline Progress Bar**: Subtle `2 dp` bottom-edge clipped progress line (`#058CF5` → `#015DE6`) reflecting playback progress.
- **Left Group** (`gap: 10 dp`, `Expanded`):
  - Artwork tile: `40 × 40 dp`, `radius: 10 dp`. Displays track artwork if available, otherwise `apple-blue-2026` gradient with `music_note` (`20 dp`, white).
  - Text stack: Track title (`14 sp` SemiBold, `textPrimary`, `maxLines: 1`, ellipsis) + subtitle (`11 sp` Regular, `textSecondary`, tabular, e.g., `Daft Punk · 2:14 / 4:58`).
- **Right Group** (`gap: 6 dp`):
  - Play/Pause button: `36 × 36 dp` circular `m3-chip`, icon `pause` / `play_arrow` (`20 dp`).
  - Next Track button: `36 × 36 dp` circular `m3-chip`, icon `skip_next` (`20 dp`).
- **Gestures**: Tap anywhere on bar → opens `Now Playing` modal/route; horizontal swipe on mini-player → optional skip previous/next.

### 5.4 Material 3 Bottom Navigation Bar (`PocketPodBottomNav`)
- **Surface**: `navBg` (`#FFFFFF` Light / `#18191E` Charcoal), `1px` top `navBorder`.
- **Padding**: `EdgeInsets.fromLTRB(8, 8, 8, 6 + bottomSafeArea)`.
- **4 Root Destinations** (audio-only v1):
  1. **Playlists** — icon `queue_music` (`Icons.queue_music_rounded`)
  2. **Artists** — icon `person` (`Icons.person_outline_rounded` / `Icons.person_rounded`)
  3. **Songs** — icon `music_note` (`Icons.music_note_rounded`)
  4. **Albums** — icon `album` (`Icons.album_outlined` / `Icons.album_rounded`)
- **Item Anatomy** (`width: 76 dp`, `gap: 3 dp`):
  - Active indicator pill: `56 × 28 dp`, `radiusFull`, fill `navPillBg` (`#DBEAFE` light / `rgba(5,140,245,0.22)` dark), icon `20 dp` in `navPillText` (`#015DE6` light / `#60A5FA` dark).
  - Inactive icon container: `56 × 28 dp`, transparent, icon `20 dp` in `textSecondary`.
  - Label: `11 sp`, `600` SemiBold in `textPrimary` when active; `500` Medium in `textSecondary` when inactive.

---

## 6. Reusable Component Library Specifications

### 6.1 `PocketPodRowCard` (Standalone Card Row — Artists, Playlists, Tracklist, Queue)
- **Default State**: `cardBg`, `1px cardBorder`, `radius: 16 dp` (`14 dp` for Detail Tracklist, `15 dp` for Queue), padding `px: 14, py: 11` (`px: 12, py: 10` for Queue).
- **Selected / Now-Playing State (`row-card-selected`)**: `kPocketPodBlueGradient`, `1px rgba(255,255,255,0.24)` border, blue glow shadow, specular top inset. Leading icon/avatar tile becomes `bg: rgba(255,255,255,0.20)` + `1px rgba(255,255,255,0.30)`. All text switches to `#FFFFFF` (primary) and `rgba(255,255,255,0.85..0.95)` (secondary/trailing).

### 6.2 `PocketPodGroupedCard` (iOS-Inspired Grouped List — Settings, Sync Rules, Songs Sections, Search Groups)
- **Container**: `cardBg`, `1px cardBorder`, `radius: 16 dp`, `clipBehavior: Clip.antiAlias`, subtle shadow `0 2px 8px rgba(15,23,42,0.03..0.04)`.
- **Section Eyebrow**: Placed `6..8 dp` above card, `px: 4..6 dp`, `11 sp` Bold uppercase (`tracking: 0.6 px`, `sectionLabel` / `textSecondary`). Optional right-aligned hint or action link (`11 sp` SemiBold `#015DE6` light / `#60A5FA` dark).
- **Internal Rows**: Separated by `1px` `rowDivider` (omitted after last row). Active song row inside a grouped card fills full width edge-to-edge with `kPocketPodBlueGradient` (`song-row-selected`).

### 6.3 `PocketPodChip` (`m3-chip` & `apple-blue-2026` Pill)
- **Compact Pill**: `h: 28..30 dp`, `px: 10..12 dp`, `radiusFull`, `11–12 sp` SemiBold.
- **Standard Pill**: `h: 32..34 dp`, `px: 11..12 dp`, `radiusFull`, `12 sp` SemiBold.
- **Circular Icon Chip**: `32 × 32 dp` (Now Playing Prev/Next), `36 × 36 dp` (Settings / Mini-Player), `40 × 40 dp` (Queue bottom dock).

### 6.4 `PocketPodSwitch` (`ios-switch`)
- **Outer Pill**: `46 × 26 dp`, `radiusFull`, `padding: 2 dp`.
- **On Track**: `kPocketPodBlueGradient`, knob aligned right (`Alignment.centerRight`).
- **Off Track**: `toggleOff` (`#CBD5E1` light / `#3F424E` dark), knob aligned left (`Alignment.centerLeft`).
- **Knob**: `22 × 22 dp` circle, `#FFFFFF`, shadow `0 1px 4px rgba(0,0,0,0.28)`.

### 6.5 `PocketPodSegmentedControl` (Theme Mode Selector in Settings)
- **Purpose**: 3-way pill selector (`Light` | `Charcoal` | `System`) matching the Stitch chip & Apple Blue DNA.
- **Container**: `chipBg` (`#E5ECF6` light / `#2A2C34` dark), `radiusFull`, `padding: 3 dp`, `h: 34 dp`.
- **Active Segment**: `kPocketPodBlueGradient`, `radiusFull`, white `12 sp` SemiBold label, subtle blue shadow.
- **Inactive Segment**: Transparent fill, `chipText` `12 sp` Medium label.

### 6.6 `PocketPodSlider` (Scrubber, Volume, & Vertical 5-Band EQ Fader)
- **Track Thickness**: `5 dp` (Now Playing scrubber & EQ vertical tracks), `4 dp` (Volume slider).
- **Inactive Track**: `sliderTrackBg`, `radiusFull`.
- **Active Fill**: Horizontal (`90deg`) or Vertical (`180deg`) `#058CF5` → `#015DE6`, `radiusFull`.
- **Tactile Thumb**: `16 × 16 dp` (Scrubber), `14 × 14 dp` (Volume & EQ faders). Radial gradient `#FFFFFF` → `#E2E8F0` → `#CBD5E1` with crisp drop shadow `0 2px 6px rgba(0,0,0,0.45)`.

### 6.7 `PocketPodSearchBar`
- **Inline (Songs Tab)**: `h: 36 dp`, `px: 12 dp`, `radiusFull`, `searchBg`, `1px searchBorder`. Leading `search` (`17 dp`, `textSecondary`), `13 sp` Medium text, conditional `20 × 20` clear (`close` `15 dp`) button.
- **Active Global (Search Results)**: `h: 38 dp`, `px: 12 dp`, `radiusFull`, `searchBg` (`0.95` opacity), `1.5px searchBorderFocused`. Leading `search` (`17 dp`, `#015DE6` light / `#60A5FA` dark), `13 sp` SemiBold text, clear button, paired with right-aligned `Cancel` text button (`13 sp` SemiBold).

### 6.8 `PocketPodAlphabetRail` (A–Z Scrubber on Songs Tab)
- **Position**: Floating right rail (`right: 6 dp`, `top: 14 dp`, `bottom: 10 dp`), `width: 22 dp`, `radiusFull`, `py: 8 dp`.
- **Surface**: `BackdropFilter(sigma: 12)` + `azRailBg` + `1px cardBorder`.
- **Letters**: `A`–`Z` + `#`, `9 sp` Bold, `height: 1.0`, `azRailText`; active letter highlights in `#015DE6` (Light) / `#60A5FA` (Charcoal). Supports both tap and vertical drag scrubbing with haptic tick feedback.

### 6.9 Hi-Res / Format Badges
- **On Artwork Overlay**: `px: 6, py: 2`, `radiusFull`, `rgba(0,0,0,0.55)`, `9 sp` Bold `#FFFFFF`, `tracking: 0.3px` (e.g., `24-BIT`, `FLAC`).
- **On Selected Blue Row**: `px: 5, py: 1`, `radius: 4 dp`, `rgba(255,255,255,0.20)`, `9 sp` Bold `#FFFFFF`.
- **On Neutral Row**: `px: 5, py: 1`, `radius: 4 dp`, `chipBg`, `9 sp` Bold `chipText`.

---

## 7. Material Symbols → Flutter Icon Mapping

| Stitch Material Symbol | Recommended Flutter `Icons` | Used On |
| :--- | :--- | :--- |
| `queue_music` | `Icons.queue_music_rounded` | Playlists tab, Now Playing Queue button, On-The-Go |
| `person` | `Icons.person_outline_rounded` / `Icons.person_rounded` | Artists tab, Top Result artist avatar |
| `music_note` | `Icons.music_note_rounded` | Songs tab, Mini-player fallback art |
| `album` | `Icons.album_outlined` / `Icons.album_rounded` | Albums tab, Search album fallback |
| `settings` | `Icons.settings_outlined` | Top bar Settings trigger |
| `search` | `Icons.search_rounded` | Search bar & top bar Search trigger |
| `equalizer` | `Icons.equalizer_rounded` | Now Playing pill, active playing track indicator |
| `chevron_right` / `chevron_left` | `Icons.chevron_right_rounded` / `Icons.chevron_left_rounded` | Row disclosures, pills |
| `arrow_back` | `Icons.arrow_back_rounded` | Detail & settings back button |
| `play_arrow` / `pause` | `Icons.play_arrow_rounded` / `Icons.pause_rounded` | Transport & mini-player |
| `skip_previous` / `skip_next` | `Icons.skip_previous_rounded` / `Icons.skip_next_rounded` | Track skip controls |
| `replay_10` / `forward_10` | `Icons.replay_10_rounded` / `Icons.forward_10_rounded` (dynamically `replay_5`/`30` or custom badge for `15s`) | Configurable seek step controls |
| `shuffle` / `repeat` | `Icons.shuffle_rounded` / `Icons.repeat_rounded` / `Icons.repeat_one_rounded` | Playback mode toggles |
| `volume_down` / `volume_up` | `Icons.volume_down_rounded` / `Icons.volume_up_rounded` | Volume slider, Sound Check icon |
| `headphones` | `Icons.headphones_rounded` | Audio output device pill |
| `drag_handle` | `Icons.drag_handle_rounded` | Queue & playlist reorder handle |
| `playlist_add` | `Icons.playlist_add_rounded` | Save Queue as Playlist |
| `clear_all` | `Icons.clear_all_rounded` | Clear Up Next Queue |
| `folder_open` / `create_new_folder` | `Icons.folder_open_rounded` / `Icons.create_new_folder_outlined` | Watched Folders |
| `sd_card` / `usb` / `download` | `Icons.sd_card_outlined` / `Icons.usb_rounded` / `Icons.download_rounded` | Storage locations & USB auto-scan |
| `sync` | `Icons.sync_rounded` | Library Rescan button |
| `graphic_eq` | `Icons.graphic_eq_rounded` | Equalizer row icon |
| `all_inclusive` | `Icons.all_inclusive_rounded` | Gapless Playback row icon |
| `library_music` | `Icons.library_music_outlined` | Demo Library toggle icon (Settings adaptation) |
| `palette` / `contrast` | `Icons.contrast_rounded` | Theme Mode row icon (Settings adaptation) |
| `star` / `schedule` / `nightlight` | `Icons.star_rounded` / `Icons.schedule_rounded` / `Icons.nightlight_round` | Smart & custom playlist icons |
| `sort` / `add` / `close` / `check` | `Icons.sort_rounded` / `Icons.add_rounded` / `Icons.close_rounded` / `Icons.check_rounded` | Sort, New Playlist, Clear Search, Active EQ preset |
