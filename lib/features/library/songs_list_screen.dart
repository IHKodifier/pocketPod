import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import 'track_action_sheet.dart';

/// Alphabetical A–Z Songs tab matching Google Stitch `Songs (A–Z) List 2026`
/// (Daylight & Smoked Charcoal themes) with interactive floating A–Z index rail.
class SongsListScreen extends ConsumerStatefulWidget {
  const SongsListScreen({super.key});

  @override
  ConsumerState<SongsListScreen> createState() => _SongsListScreenState();
}

class _SongsListScreenState extends ConsumerState<SongsListScreen> {
  static const List<String> _kAlphabet = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
    '#',
  ];

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _filterController = TextEditingController();

  String _filterQuery = '';
  String? _activeLetter;
  bool _isScrubbingRail = false;

  // Cached layout offsets & grouped tracks so scroll/rail updates are O(1).
  Map<String, double> _sectionOffsets = const {};
  List<_SongSection> _currentSections = const [];
  List<Track>? _cachedSourceTracks;
  String? _cachedFilterQuery;
  List<Track> _cachedSortedTracks = const [];
  Duration _cachedTotalDuration = Duration.zero;
  Set<String> _cachedActiveLetters = const {};
  TextScaler? _cachedTextScaler;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollChanged);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollChanged);
    _scrollController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  void _onScrollChanged() {
    if (_isScrubbingRail || _currentSections.isEmpty) return;
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset + 24;
    String? matched;
    for (final section in _currentSections) {
      final secOffset = _sectionOffsets[section.letter] ?? 0;
      if (secOffset <= offset) {
        matched = section.letter;
      } else {
        break;
      }
    }
    matched ??= _currentSections.first.letter;
    if (matched != _activeLetter) {
      setState(() => _activeLetter = matched);
    }
  }

  void _jumpToLetter(String letter, {required bool animate}) {
    if (_currentSections.isEmpty || !_scrollController.hasClients) return;

    // If the exact letter has no songs, snap to the nearest existing section
    // at or before it (or first section after).
    String? targetLetter;
    if (_sectionOffsets.containsKey(letter)) {
      targetLetter = letter;
    } else {
      final requestedIdx = _kAlphabet.indexOf(letter);
      for (var i = requestedIdx; i >= 0; i--) {
        if (_sectionOffsets.containsKey(_kAlphabet[i])) {
          targetLetter = _kAlphabet[i];
          break;
        }
      }
      targetLetter ??= _currentSections.first.letter;
    }

    if (_activeLetter != targetLetter) {
      HapticFeedback.selectionClick();
      setState(() => _activeLetter = targetLetter);
    }

    final rawOffset = _sectionOffsets[targetLetter] ?? 0.0;
    final clamped = rawOffset.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );

    if (animate) {
      _scrollController.animateTo(
        clamped,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(clamped);
    }
  }

  List<Track> _filterAndSort(List<Track> allTracks) {
    final query = _filterQuery.trim().toLowerCase();
    final filtered = query.isEmpty
        ? List<Track>.from(allTracks)
        : allTracks.where((t) {
            return t.title.toLowerCase().contains(query) ||
                t.artist.toLowerCase().contains(query) ||
                t.album.toLowerCase().contains(query);
          }).toList();

    filtered.sort((a, b) {
      final cmp = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      if (cmp != 0) return cmp;
      return a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
    });
    return filtered;
  }

  List<_SongSection> _groupTracksByLetter(List<Track> sortedTracks) {
    final buckets = <String, List<_IndexedTrack>>{};
    for (var i = 0; i < sortedTracks.length; i++) {
      final track = sortedTracks[i];
      final letter = _sectionLetterFor(track.title);
      buckets.putIfAbsent(letter, () => <_IndexedTrack>[]).add(
            _IndexedTrack(track: track, flatIndex: i),
          );
    }

    final sections = <_SongSection>[];
    for (final letter in _kAlphabet) {
      final list = buckets[letter];
      if (list != null && list.isNotEmpty) {
        sections.add(_SongSection(letter: letter, items: list));
      }
    }
    return sections;
  }

  static String _sectionLetterFor(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return '#';
    final first = trimmed[0].toUpperCase();
    final code = first.codeUnitAt(0);
    if (code >= 65 && code <= 90) {
      return first;
    }
    return '#';
  }

  void _ensureTracksComputed(List<Track> allTracks) {
    if (identical(allTracks, _cachedSourceTracks) &&
        _filterQuery == _cachedFilterQuery) {
      return;
    }
    final sorted = _filterAndSort(allTracks);
    final totalDurationMs = sorted.fold<int>(
      0,
      (sum, t) => sum + t.durationMs,
    );
    final sections = _groupTracksByLetter(sorted);

    _cachedSourceTracks = allTracks;
    _cachedFilterQuery = _filterQuery;
    _cachedSortedTracks = sorted;
    _cachedTotalDuration = Duration(milliseconds: totalDurationMs);
    _currentSections = sections;
    _cachedActiveLetters = sections.map((s) => s.letter).toSet();
    _cachedTextScaler = null;
  }

  void _computeSectionOffsets(
    List<_SongSection> sections,
    TextScaler textScaler,
  ) {
    if (_cachedTextScaler == textScaler) {
      return;
    }
    // Matches exact vertical geometry of each section in the ListView:
    // Top list padding = 8 dp
    // Section header (SectionLabel) = 20 dp
    // GroupedCard border = 2 dp
    // Each row (TrackListTile) = text height (18 + 2 + 16 = 36 scaled) + 18 vertical padding
    // Internal 1px dividers = (rows - 1) * 1 dp
    // Gap after section = 10 dp
    final rowHeight = textScaler.scale(36.0) + 18.0;
    const headerHeight = 20.0;
    const cardBorderHeight = 2.0;
    const sectionBottomGap = 10.0;

    final offsets = <String, double>{};
    var cursor = 8.0;
    for (final section in sections) {
      offsets[section.letter] = cursor;
      final rows = section.items.length;
      final cardHeight =
          cardBorderHeight + (rows * rowHeight) + ((rows - 1).clamp(0, rows));
      cursor += headerHeight + cardHeight + sectionBottomGap;
    }

    _currentSections = sections;
    _sectionOffsets = offsets;
    _cachedTextScaler = textScaler;
  }

  void _openGlobalSearchWithQuery() {
    ref.read(searchQueryProvider.notifier).state = _filterQuery.trim();
    context.push('/search');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final songsAsync = ref.watch(songsProvider);
    final currentTrackId = ref.watch(
      playbackStateProvider.select(
        (asyncState) => asyncState.valueOrNull?.currentTrack?.id,
      ),
    );
    final demoEnabled = ref.watch(
      settingsControllerProvider.select((s) => s.demoLibraryEnabled),
    );

    final allTracks = songsAsync.valueOrNull ?? const <Track>[];
    _ensureTracksComputed(allTracks);
    final sortedTracks = _cachedSortedTracks;
    final totalDuration = _cachedTotalDuration;

    final String? titleBadge;
    final String? subtitle;
    if (songsAsync.hasValue) {
      titleBadge = _filterQuery.trim().isNotEmpty
          ? '${sortedTracks.length} ${sortedTracks.length == 1 ? 'match' : 'matches'}'
          : '${sortedTracks.length} ${sortedTracks.length == 1 ? 'track' : 'tracks'}';
      subtitle = sortedTracks.isNotEmpty
          ? '${DurationFormatter.formatSummary(totalDuration)} total'
          : null;
    } else {
      titleBadge = null;
      subtitle = null;
    }

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        title: 'Songs',
        titleBadge: titleBadge,
        subtitle: subtitle,
        onSettingsTap: () => context.push('/settings'),
        onSearchTap: () => context.push('/search'),
        showThemeToggle: true,
        showNowPlaying: currentTrackId != null,
        onNowPlayingTap: () => context.push('/now-playing'),
        trailingTitleWidget: PocketPodChip(
          label: 'Shuffle All',
          leadingIcon: Icons.shuffle_rounded,
          height: 30,
          horizontalPadding: 11,
          iconSize: 15,
          fontSize: 11,
          onTap: sortedTracks.isEmpty
              ? null
              : () {
                  final shuffled = List<Track>.from(sortedTracks)..shuffle();
                  ref.read(audioControllerProvider).setQueueAndPlay(
                        shuffled,
                        initialIndex: 0,
                        autoPlay: true,
                      );
                },
        ),
        bottomChild: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: SearchInputPill(
            controller: _filterController,
            hintText: 'Filter songs, artists, albums...',
            onChanged: (value) => setState(() => _filterQuery = value),
            onSubmitted: (_) => _openGlobalSearchWithQuery(),
          ),
        ),
      ),
      body: songsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: PocketPodCard(
              borderRadius: PocketPodRadii.cardLg,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 32,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(height: PocketPodSpacing.space8),
                  Text(
                    'Unable to load songs.',
                    style: PocketPodTypography.bodyMedium(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: PocketPodSpacing.space12),
                  PocketPodChip(
                    label: 'Retry',
                    primary: true,
                    onTap: () => ref.invalidate(songsProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (tracks) {
          if (tracks.isEmpty) {
            return _SongsEmptyState(
              demoEnabled: demoEnabled,
              onOpenSettings: () => context.push('/settings'),
              onEnableDemo: () => ref
                  .read(settingsControllerProvider.notifier)
                  .setDemoLibraryEnabled(true),
            );
          }

          if (sortedTracks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: PocketPodCard(
                  borderRadius: PocketPodRadii.cardLg,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 32,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(height: PocketPodSpacing.space10),
                      Text(
                        'No songs match "${_filterQuery.trim()}"',
                        textAlign: TextAlign.center,
                        style: PocketPodTypography.bodyMedium(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: PocketPodSpacing.space12),
                      Wrap(
                        spacing: PocketPodSpacing.space8,
                        runSpacing: PocketPodSpacing.space8,
                        alignment: WrapAlignment.center,
                        children: [
                          PocketPodChip(
                            label: 'Search All Library',
                            leadingIcon: Icons.search_rounded,
                            primary: true,
                            onTap: _openGlobalSearchWithQuery,
                          ),
                          PocketPodChip(
                            label: 'Clear Filter',
                            onTap: () {
                              _filterController.clear();
                              setState(() => _filterQuery = '');
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final sections = _currentSections;
          _computeSectionOffsets(sections, MediaQuery.textScalerOf(context));
          final activeLetters = _cachedActiveLetters;
          final resolvedActiveLetter =
              _activeLetter ?? sections.first.letter;

          return Stack(
            children: [
              ListView.builder(
                controller: _scrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(400),
                padding: const EdgeInsets.fromLTRB(14, 8, 36, 16),
                itemCount: sections.length,
                itemBuilder: (context, sectionIndex) {
                  final section = sections[sectionIndex];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SectionLabel(
                          title: section.letter,
                          padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                        ),
                        PocketPodGroupedCard(
                          borderRadius: PocketPodRadii.card,
                          children: section.items.map((item) {
                            final track = item.track;
                            final isPlayingTrack = currentTrackId == track.id;
                            return TrackListTile(
                              track: track,
                              standaloneCard: false,
                              isPlaying: isPlayingTrack,
                              showQualityBadge: track.isHiRes,
                              onTap: () => ref
                                  .read(audioControllerProvider)
                                  .setQueueAndPlay(
                                    sortedTracks,
                                    initialIndex: item.flatIndex,
                                    autoPlay: true,
                                  ),
                              onLongPress: () => showTrackActionSheet(
                                context,
                                ref,
                                track,
                              ),
                              trailing: TrackMoreButton(
                                onBlue: isPlayingTrack,
                                onTap: () => showTrackActionSheet(
                                  context,
                                  ref,
                                  track,
                                ),
                              ),
                            );
                          }).toList(growable: false),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // Floating interactive A–Z quick-scrubber rail
              Positioned(
                right: 6,
                top: 10,
                bottom: 10,
                child: _AlphabetIndexRail(
                  letters: _kAlphabet,
                  availableLetters: activeLetters,
                  activeLetter: resolvedActiveLetter,
                  onLetterSelected: (letter, {required bool isDrag}) {
                    _jumpToLetter(letter, animate: !isDrag);
                  },
                  onScrubStateChanged: (scrubbing) {
                    if (_isScrubbingRail != scrubbing) {
                      setState(() => _isScrubbingRail = scrubbing);
                    }
                  },
                ),
              ),

              // Floating letter indicator pill while scrubbing the A–Z rail
              if (_isScrubbingRail && _activeLetter != null)
                Positioned(
                  right: 40,
                  top: 24,
                  child: IgnorePointer(
                    child: Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: colors.appleBlueGradient,
                        borderRadius: BorderRadius.circular(
                          PocketPodRadii.cardSm,
                        ),
                        boxShadow: PocketPodShadows.appleBluePill,
                      ),
                      child: Text(
                        _activeLetter!,
                        style: PocketPodTypography.detailTitle(
                          color: PocketPodPalette.pureWhite,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _IndexedTrack {
  const _IndexedTrack({
    required this.track,
    required this.flatIndex,
  });

  final Track track;
  final int flatIndex;
}

class _SongSection {
  const _SongSection({
    required this.letter,
    required this.items,
  });

  final String letter;
  final List<_IndexedTrack> items;
}

class _AlphabetIndexRail extends StatelessWidget {
  const _AlphabetIndexRail({
    required this.letters,
    required this.availableLetters,
    required this.activeLetter,
    required this.onLetterSelected,
    required this.onScrubStateChanged,
  });

  final List<String> letters;
  final Set<String> availableLetters;
  final String activeLetter;
  final void Function(String letter, {required bool isDrag}) onLetterSelected;
  final ValueChanged<bool> onScrubStateChanged;

  void _selectForLocalY(double dy, double totalHeight, {required bool isDrag}) {
    if (totalHeight <= 0 || letters.isEmpty) return;
    const verticalPad = 8.0;
    final usable = (totalHeight - verticalPad * 2).clamp(1.0, totalHeight);
    final normalized = ((dy - verticalPad) / usable).clamp(0.0, 0.9999);
    final idx = (normalized * letters.length).floor().clamp(0, letters.length - 1);
    onLetterSelected(letters[idx], isDrag: isDrag);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final radius = BorderRadius.circular(PocketPodRadii.full);

    return LayoutBuilder(
      builder: (context, constraints) {
        final railHeight = constraints.maxHeight;
        if (railHeight < 200) {
          return const SizedBox.shrink();
        }
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            onScrubStateChanged(true);
            _selectForLocalY(
              details.localPosition.dy,
              railHeight,
              isDrag: false,
            );
          },
          onTapUp: (_) => onScrubStateChanged(false),
          onTapCancel: () => onScrubStateChanged(false),
          onVerticalDragStart: (details) {
            onScrubStateChanged(true);
            _selectForLocalY(
              details.localPosition.dy,
              railHeight,
              isDrag: true,
            );
          },
          onVerticalDragUpdate: (details) {
            _selectForLocalY(
              details.localPosition.dy,
              railHeight,
              isDrag: true,
            );
          },
          onVerticalDragEnd: (_) => onScrubStateChanged(false),
          onVerticalDragCancel: () => onScrubStateChanged(false),
          child: RepaintBoundary(
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  width: 22,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.azRailBg,
                    borderRadius: radius,
                    border: Border.all(color: colors.cardBorder, width: 1),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: letters.map((letter) {
                      final isActive = letter == activeLetter;
                      final isAvailable = availableLetters.contains(letter);
                      final color = isActive
                          ? colors.accentText
                          : isAvailable
                              ? colors.azRailText
                              : colors.azRailText.withValues(alpha: 0.42);
                      return Expanded(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              letter,
                              style: PocketPodTypography.microTag(color: color)
                                  .copyWith(
                                fontWeight: isActive
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SongsEmptyState extends StatelessWidget {
  const _SongsEmptyState({
    required this.demoEnabled,
    required this.onOpenSettings,
    required this.onEnableDemo,
  });

  final bool demoEnabled;
  final VoidCallback onOpenSettings;
  final VoidCallback onEnableDemo;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: PocketPodCard(
          borderRadius: PocketPodRadii.cardLg,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  gradient: colors.appleBlueGradient,
                  borderRadius: BorderRadius.circular(PocketPodRadii.card),
                  boxShadow: PocketPodShadows.appleBluePill,
                ),
                child: const Icon(
                  Icons.music_note_rounded,
                  size: 28,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space14),
              Text(
                'No Songs Indexed',
                style: PocketPodTypography.cardTitleLarge(
                  color: colors.textPrimary,
                  weight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space6),
              Text(
                'Point PocketPod to a local folder in Settings or turn on the built-in Demo Library.',
                textAlign: TextAlign.center,
                style: PocketPodTypography.captionMeta(
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: PocketPodSpacing.space16),
              Wrap(
                spacing: PocketPodSpacing.space8,
                runSpacing: PocketPodSpacing.space8,
                alignment: WrapAlignment.center,
                children: [
                  PocketPodChip(
                    label: 'Watched Folders',
                    leadingIcon: Icons.folder_open_rounded,
                    primary: true,
                    height: 36,
                    horizontalPadding: 14,
                    onTap: onOpenSettings,
                  ),
                  if (!demoEnabled)
                    PocketPodChip(
                      label: 'Enable Demo Library',
                      leadingIcon: Icons.library_music_outlined,
                      height: 36,
                      horizontalPadding: 14,
                      onTap: onEnableDemo,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
