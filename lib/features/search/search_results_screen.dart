import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contracts/contracts.dart';
import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../library/track_action_sheet.dart';

enum _SearchScope {
  all('All'),
  songs('Songs'),
  artists('Artists'),
  albums('Albums'),
  playlists('Playlists');

  const _SearchScope(this.label);
  final String label;
}

/// Global local-library search screen matching Google Stitch `Search Results 2026`
/// (Daylight & Smoked Charcoal themes).
class SearchResultsScreen extends ConsumerStatefulWidget {
  const SearchResultsScreen({super.key});

  @override
  ConsumerState<SearchResultsScreen> createState() =>
      _SearchResultsScreenState();
}

class _SearchResultsScreenState extends ConsumerState<SearchResultsScreen> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  _SearchScope _scope = _SearchScope.all;

  @override
  void initState() {
    super.initState();
    final initialQuery = ref.read(searchQueryProvider);
    _controller = TextEditingController(text: initialQuery);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _updateQuery(String value) {
    ref.read(searchQueryProvider.notifier).state = value;
  }

  void _applySuggestion(String query) {
    _controller.text = query;
    _controller.selection = TextSelection.fromPosition(
      TextPosition(offset: query.length),
    );
    _updateQuery(query);
  }

  void _handleBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/artists');
    }
  }

  void _handleCancel() {
    _controller.clear();
    _updateQuery('');
    _handleBack();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final query = ref.watch(searchQueryProvider);
    final trimmedQuery = query.trim();
    final resultsAsync = ref.watch(searchResultsProvider);
    final playback = ref.watch(currentPlaybackStateProvider);

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        onBack: _handleBack,
        backLabel: 'Library',
        pillBackButton: true,
        showThemeToggle: true,
        showNowPlaying: playback.hasTrack,
        onNowPlayingTap: () => context.push('/now-playing'),
        bottomChild: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: SearchInputPill(
                controller: _controller,
                focusNode: _focusNode,
                autofocus: true,
                emphasized: true,
                showCancelButton: true,
                hintText: 'Artists, albums, songs, playlists...',
                onChanged: _updateQuery,
                onClear: () => _updateQuery(''),
                onCancel: _handleCancel,
              ),
            ),
            const SizedBox(height: PocketPodSpacing.space8),
            SizedBox(
              height: 30,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 2),
                itemCount: _SearchScope.values.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: PocketPodSpacing.space6),
                itemBuilder: (context, index) {
                  final scope = _SearchScope.values[index];
                  final isSelected = scope == _scope;
                  return PocketPodChip(
                    label: scope.label,
                    primary: isSelected,
                    height: 28,
                    horizontalPadding: 12,
                    fontSize: 11,
                    onTap: () => setState(() => _scope = scope),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      body: trimmedQuery.isEmpty
          ? _InitialSearchView(
              onSelectQuery: _applySuggestion,
              onOpenArtist: (artist) => context.push(
                '/artists/${Uri.encodeComponent(artist.name)}',
              ),
              onOpenPlaylist: (playlist) => context.push(
                '/playlists/${Uri.encodeComponent(playlist.id)}',
              ),
            )
          : resultsAsync.when(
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
                          'Unable to search local library.',
                          style: PocketPodTypography.bodyMedium(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: PocketPodSpacing.space12),
                        PocketPodChip(
                          label: 'Retry',
                          primary: true,
                          onTap: () => ref.invalidate(searchResultsProvider),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              data: (results) => _buildResultsBody(
                context,
                colors,
                trimmedQuery,
                results,
                playback,
              ),
            ),
    );
  }

  Widget _buildResultsBody(
    BuildContext context,
    PocketPodColors colors,
    String query,
    LibrarySearchResult results,
    PlaybackStateSnapshot playback,
  ) {
    final showArtists =
        (_scope == _SearchScope.all || _scope == _SearchScope.artists) &&
            results.artists.isNotEmpty;
    final showAlbums =
        (_scope == _SearchScope.all || _scope == _SearchScope.albums) &&
            results.albums.isNotEmpty;
    final showSongs =
        (_scope == _SearchScope.all || _scope == _SearchScope.songs) &&
            results.tracks.isNotEmpty;
    final showPlaylists =
        (_scope == _SearchScope.all || _scope == _SearchScope.playlists) &&
            results.playlists.isNotEmpty;

    final hasVisibleResults =
        showArtists || showAlbums || showSongs || showPlaylists;

    if (!hasVisibleResults) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: PocketPodCard(
            borderRadius: PocketPodRadii.cardLg,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.search_off_rounded,
                  size: 34,
                  color: colors.textSecondary,
                ),
                const SizedBox(height: PocketPodSpacing.space10),
                Text(
                  'No local results for "$query"',
                  textAlign: TextAlign.center,
                  style: PocketPodTypography.cardTitleLarge(
                    color: colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space6),
                Text(
                  _scope == _SearchScope.all
                      ? 'Try searching for a different artist, album, track, or playlist.'
                      : 'No matches under ${_scope.label}. Try switching back to All.',
                  textAlign: TextAlign.center,
                  style: PocketPodTypography.captionMeta(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space14),
                Wrap(
                  spacing: PocketPodSpacing.space8,
                  runSpacing: PocketPodSpacing.space8,
                  alignment: WrapAlignment.center,
                  children: [
                    if (_scope != _SearchScope.all)
                      PocketPodChip(
                        label: 'Show All Results',
                        primary: true,
                        onTap: () => setState(() => _scope = _SearchScope.all),
                      ),
                    PocketPodChip(
                      label: 'Clear Search',
                      primary: _scope == _SearchScope.all,
                      onTap: () {
                        _controller.clear();
                        _updateQuery('');
                        _focusNode.requestFocus();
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

    final topResult = _scope == _SearchScope.all
        ? _pickTopResult(query, results)
        : null;
    final currentTrackId = playback.currentTrack?.id;

    final displayedArtists = _scope == _SearchScope.all &&
            results.artists.length > 4
        ? results.artists.sublist(0, 4)
        : results.artists;
    final displayedAlbums = _scope == _SearchScope.all &&
            results.albums.length > 4
        ? results.albums.sublist(0, 4)
        : results.albums;
    final displayedSongs = _scope == _SearchScope.all &&
            results.tracks.length > 5
        ? results.tracks.sublist(0, 5)
        : results.tracks;
    final displayedPlaylists = _scope == _SearchScope.all &&
            results.playlists.length > 4
        ? results.playlists.sublist(0, 4)
        : results.playlists;

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 20),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (topResult != null) ...[
          const SectionLabel(
            title: 'Top Result',
            padding: EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          _TopResultCard(
            topResult: topResult,
            onTap: () => _openTopResult(context, topResult),
            onPlayTap: () => _playTopResult(topResult),
          ),
          const SizedBox(height: PocketPodSpacing.space14),
        ],

        if (showArtists) ...[
          SectionLabel(
            title: 'Artists',
            trailingText: _scope == _SearchScope.all &&
                    results.artists.length <= 4
                ? '${results.artists.length} ${results.artists.length == 1 ? 'match' : 'matches'}'
                : null,
            actionLabel: _scope == _SearchScope.all &&
                    results.artists.length > 4
                ? 'See all ${results.artists.length}'
                : null,
            onActionTap: () => setState(() => _scope = _SearchScope.artists),
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          PocketPodGroupedCard(
            children: displayedArtists.map((artist) {
              final subtitle =
                  '${artist.albumCount} ${artist.albumCount == 1 ? 'Album' : 'Albums'} · '
                  '${artist.trackCount} ${artist.trackCount == 1 ? 'Song' : 'Songs'}';
              return _SearchEntityRow(
                leading: ArtistAvatar(
                  artistName: artist.name,
                  initials: artist.initials,
                  size: 34,
                  borderRadius: PocketPodRadii.sm,
                  imagePath: artist.sampleArtwork,
                  imageBytes: artist.sampleArtworkBytes,
                ),
                title: artist.name,
                subtitle: artist.isHiRes ? '$subtitle · 24-bit' : subtitle,
                onTap: () => context.push(
                  '/artists/${Uri.encodeComponent(artist.name)}',
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: PocketPodSpacing.space14),
        ],

        if (showAlbums) ...[
          SectionLabel(
            title: 'Albums',
            trailingText: _scope == _SearchScope.all &&
                    results.albums.length <= 4
                ? '${results.albums.length} ${results.albums.length == 1 ? 'match' : 'matches'}'
                : null,
            actionLabel: _scope == _SearchScope.all &&
                    results.albums.length > 4
                ? 'See all ${results.albums.length}'
                : null,
            onActionTap: () => setState(() => _scope = _SearchScope.albums),
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          PocketPodGroupedCard(
            children: displayedAlbums.map((album) {
              final parts = <String>[
                album.artist,
                if (album.year != null) '${album.year}',
                '${album.trackCount} ${album.trackCount == 1 ? 'Song' : 'Songs'}',
              ];
              final upperFmt = album.formatLabel.trim().toUpperCase();
              final isLossless = upperFmt == 'FLAC' ||
                  upperFmt == 'ALAC' ||
                  upperFmt == 'WAV' ||
                  upperFmt == 'AIFF';
              return _SearchEntityRow(
                leading: AlbumArtwork(
                  artworkPath: album.artworkPath,
                  artworkBytes: album.artworkBytes,
                  title: album.name,
                  artist: album.artist,
                  size: 34,
                  borderRadius: PocketPodRadii.sm,
                ),
                title: album.name,
                subtitle: parts.join(' · '),
                badge: isLossless
                    ? QualityBadge(
                        label: upperFmt,
                        style: QualityBadgeStyle.neutral,
                      )
                    : null,
                onTap: () => context.push(
                  '/albums/${Uri.encodeComponent(album.artist)}/${Uri.encodeComponent(album.name)}',
                ),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: PocketPodSpacing.space14),
        ],

        if (showSongs) ...[
          SectionLabel(
            title: 'Songs',
            trailingText: _scope == _SearchScope.all &&
                    results.tracks.length <= 5
                ? '${results.tracks.length} ${results.tracks.length == 1 ? 'match' : 'matches'}'
                : null,
            actionLabel: _scope == _SearchScope.all &&
                    results.tracks.length > 5
                ? 'See all ${results.tracks.length}'
                : null,
            onActionTap: () => setState(() => _scope = _SearchScope.songs),
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          PocketPodGroupedCard(
            children: List.generate(displayedSongs.length, (index) {
              final track = displayedSongs[index];
              final isPlayingTrack = currentTrackId == track.id;
              return TrackListTile(
                track: track,
                standaloneCard: false,
                isPlaying: isPlayingTrack,
                showQualityBadge: track.isHiRes,
                onTap: () => ref.read(audioControllerProvider).setQueueAndPlay(
                      results.tracks,
                      initialIndex: index,
                      autoPlay: true,
                    ),
                onLongPress: () => showTrackActionSheet(context, ref, track),
                trailing: TrackMoreButton(
                  onBlue: isPlayingTrack,
                  onTap: () => showTrackActionSheet(context, ref, track),
                ),
              );
            }),
          ),
          const SizedBox(height: PocketPodSpacing.space14),
        ],

        if (showPlaylists) ...[
          SectionLabel(
            title: 'Playlists',
            trailingText: _scope == _SearchScope.all &&
                    results.playlists.length <= 4
                ? '${results.playlists.length} ${results.playlists.length == 1 ? 'match' : 'matches'}'
                : null,
            actionLabel: _scope == _SearchScope.all &&
                    results.playlists.length > 4
                ? 'See all ${results.playlists.length}'
                : null,
            onActionTap: () => setState(() => _scope = _SearchScope.playlists),
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          PocketPodGroupedCard(
            children: displayedPlaylists.map((playlist) {
              return _SearchEntityRow(
                leading: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.chipBg,
                    borderRadius: BorderRadius.circular(PocketPodRadii.sm),
                  ),
                  child: Icon(
                    Icons.queue_music_rounded,
                    size: 18,
                    color: colors.chipText,
                  ),
                ),
                title: playlist.name,
                subtitle:
                    'Playlist · ${playlist.trackCount} ${playlist.trackCount == 1 ? 'Song' : 'Songs'}',
                onTap: () => context.push(
                  '/playlists/${Uri.encodeComponent(playlist.id)}',
                ),
              );
            }).toList(growable: false),
          ),
        ],
      ],
    );
  }

  _TopMatch? _pickTopResult(String query, LibrarySearchResult results) {
    final lower = query.toLowerCase();

    for (final artist in results.artists) {
      if (artist.name.toLowerCase().startsWith(lower)) {
        return _TopMatch.artist(artist);
      }
    }
    for (final album in results.albums) {
      if (album.name.toLowerCase().startsWith(lower)) {
        return _TopMatch.album(album);
      }
    }
    for (final track in results.tracks) {
      if (track.title.toLowerCase().startsWith(lower)) {
        return _TopMatch.track(track, results.tracks);
      }
    }

    if (results.artists.isNotEmpty) {
      return _TopMatch.artist(results.artists.first);
    }
    if (results.albums.isNotEmpty) {
      return _TopMatch.album(results.albums.first);
    }
    if (results.tracks.isNotEmpty) {
      return _TopMatch.track(results.tracks.first, results.tracks);
    }
    if (results.playlists.isNotEmpty) {
      return _TopMatch.playlist(results.playlists.first);
    }
    return null;
  }

  void _openTopResult(BuildContext context, _TopMatch match) {
    switch (match.kind) {
      case _TopMatchKind.artist:
        context.push('/artists/${Uri.encodeComponent(match.artist!.name)}');
      case _TopMatchKind.album:
        final album = match.album!;
        context.push(
          '/albums/${Uri.encodeComponent(album.artist)}/${Uri.encodeComponent(album.name)}',
        );
      case _TopMatchKind.track:
        _playTopResult(match);
      case _TopMatchKind.playlist:
        context.push('/playlists/${Uri.encodeComponent(match.playlist!.id)}');
    }
  }

  Future<void> _playTopResult(_TopMatch match) async {
    final includeDemo =
        ref.read(settingsControllerProvider).demoLibraryEnabled;
    final repo = ref.read(libraryRepositoryProvider);
    final audio = ref.read(audioControllerProvider);

    switch (match.kind) {
      case _TopMatchKind.artist:
        final tracks = await repo.getTracksByArtist(
          match.artist!.name,
          includeDemo: includeDemo,
        );
        if (tracks.isNotEmpty) {
          await audio.setQueueAndPlay(tracks, initialIndex: 0, autoPlay: true);
        }
      case _TopMatchKind.album:
        final album = match.album!;
        final tracks = await repo.getTracksByAlbum(
          album.name,
          artist: album.artist,
          includeDemo: includeDemo,
        );
        if (tracks.isNotEmpty) {
          await audio.setQueueAndPlay(tracks, initialIndex: 0, autoPlay: true);
        }
      case _TopMatchKind.track:
        final track = match.track!;
        final list = match.trackQueue ?? [track];
        final idx = list.indexWhere((t) => t.id == track.id);
        await audio.setQueueAndPlay(
          list,
          initialIndex: idx >= 0 ? idx : 0,
          autoPlay: true,
        );
      case _TopMatchKind.playlist:
        final tracks = await repo.getPlaylistTracks(
          match.playlist!.id,
          includeDemo: includeDemo,
        );
        if (tracks.isNotEmpty) {
          await audio.setQueueAndPlay(tracks, initialIndex: 0, autoPlay: true);
        }
    }
  }
}

enum _TopMatchKind { artist, album, track, playlist }

class _TopMatch {
  const _TopMatch.artist(this.artist)
      : kind = _TopMatchKind.artist,
        album = null,
        track = null,
        trackQueue = null,
        playlist = null;

  const _TopMatch.album(this.album)
      : kind = _TopMatchKind.album,
        artist = null,
        track = null,
        trackQueue = null,
        playlist = null;

  const _TopMatch.track(this.track, this.trackQueue)
      : kind = _TopMatchKind.track,
        artist = null,
        album = null,
        playlist = null;

  const _TopMatch.playlist(this.playlist)
      : kind = _TopMatchKind.playlist,
        artist = null,
        album = null,
        track = null,
        trackQueue = null;

  final _TopMatchKind kind;
  final ArtistSummary? artist;
  final AlbumSummary? album;
  final Track? track;
  final List<Track>? trackQueue;
  final Playlist? playlist;

  String get title => switch (kind) {
        _TopMatchKind.artist => artist!.name,
        _TopMatchKind.album => album!.name,
        _TopMatchKind.track => track!.title,
        _TopMatchKind.playlist => playlist!.name,
      };

  String get subtitle => switch (kind) {
        _TopMatchKind.artist =>
          'Artist · ${artist!.albumCount} ${artist!.albumCount == 1 ? 'Album' : 'Albums'} · ${artist!.trackCount} ${artist!.trackCount == 1 ? 'Song' : 'Songs'}',
        _TopMatchKind.album =>
          'Album · ${album!.artist} · ${album!.trackCount} ${album!.trackCount == 1 ? 'Song' : 'Songs'}',
        _TopMatchKind.track =>
          'Song · ${track!.artist} · ${track!.album}',
        _TopMatchKind.playlist =>
          'Playlist · ${playlist!.trackCount} ${playlist!.trackCount == 1 ? 'Song' : 'Songs'}',
      };

  IconData get icon => switch (kind) {
        _TopMatchKind.artist => Icons.person_rounded,
        _TopMatchKind.album => Icons.album_rounded,
        _TopMatchKind.track => Icons.music_note_rounded,
        _TopMatchKind.playlist => Icons.queue_music_rounded,
      };
}

class _TopResultCard extends StatelessWidget {
  const _TopResultCard({
    required this.topResult,
    required this.onTap,
    required this.onPlayTap,
  });

  final _TopMatch topResult;
  final VoidCallback onTap;
  final VoidCallback onPlayTap;

  @override
  Widget build(BuildContext context) {
    return PocketPodCard(
      selected: true,
      borderRadius: PocketPodRadii.card,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: PocketPodPalette.whiteGlass20,
              shape: BoxShape.circle,
              border: Border.all(
                color: PocketPodPalette.whiteGlass30,
                width: 1,
              ),
            ),
            child: Icon(
              topResult.icon,
              size: 22,
              color: PocketPodPalette.pureWhite,
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  topResult.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.trackRowTitle(
                    color: PocketPodPalette.pureWhite,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space2),
                Text(
                  topResult.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: PocketPodPalette.whiteSubtle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space8),
          GestureDetector(
            onTap: onPlayTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: PocketPodPalette.whiteGlass20,
                borderRadius: BorderRadius.circular(PocketPodRadii.full),
                border: Border.all(
                  color: PocketPodPalette.whiteGlass30,
                  width: 0.75,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.play_arrow_rounded,
                    size: 15,
                    color: PocketPodPalette.pureWhite,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    'Play',
                    style: PocketPodTypography.microLabel(
                      color: PocketPodPalette.pureWhite,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchEntityRow extends StatelessWidget {
  const _SearchEntityRow({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              leading,
              const SizedBox(width: PocketPodSpacing.space10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.resultRowTitle(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.subCaption(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: PocketPodSpacing.space6),
                badge!,
              ],
              const SizedBox(width: PocketPodSpacing.space6),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InitialSearchView extends ConsumerWidget {
  const _InitialSearchView({
    required this.onSelectQuery,
    required this.onOpenArtist,
    required this.onOpenPlaylist,
  });

  final ValueChanged<String> onSelectQuery;
  final ValueChanged<ArtistSummary> onOpenArtist;
  final ValueChanged<Playlist> onOpenPlaylist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final artists = ref.watch(artistsProvider).valueOrNull ?? const <ArtistSummary>[];
    final playlists = ref.watch(playlistsProvider).valueOrNull ?? const <Playlist>[];

    final quickArtists = artists.take(6).toList(growable: false);
    final quickPlaylists = playlists.take(4).toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        PocketPodCard(
          borderRadius: PocketPodRadii.cardLg,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: colors.appleBlueGradient,
                  borderRadius: BorderRadius.circular(PocketPodRadii.lg),
                ),
                child: const Icon(
                  Icons.search_rounded,
                  size: 22,
                  color: PocketPodPalette.pureWhite,
                ),
              ),
              const SizedBox(width: PocketPodSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Search Your Local Library',
                      style: PocketPodTypography.trackRowTitle(
                        color: colors.textPrimary,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Instant offline search across artists, albums, songs, and playlists.',
                      style: PocketPodTypography.captionMeta(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (quickArtists.isNotEmpty) ...[
          const SizedBox(height: PocketPodSpacing.space16),
          const SectionLabel(
            title: 'Quick Search Suggestions',
            padding: EdgeInsets.fromLTRB(6, 0, 6, 8),
          ),
          Wrap(
            spacing: PocketPodSpacing.space8,
            runSpacing: PocketPodSpacing.space8,
            children: quickArtists.map((artist) {
              return PocketPodChip(
                label: artist.name,
                leadingIcon: Icons.search_rounded,
                height: 32,
                horizontalPadding: 11,
                iconSize: 15,
                fontSize: 12,
                onTap: () => onSelectQuery(artist.name),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: PocketPodSpacing.space16),
          const SectionLabel(
            title: 'Jump to Artist',
            padding: EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          PocketPodGroupedCard(
            children: quickArtists.take(4).map((artist) {
              return _SearchEntityRow(
                leading: ArtistAvatar(
                  artistName: artist.name,
                  initials: artist.initials,
                  size: 34,
                  borderRadius: PocketPodRadii.sm,
                  imagePath: artist.sampleArtwork,
                  imageBytes: artist.sampleArtworkBytes,
                ),
                title: artist.name,
                subtitle:
                    '${artist.albumCount} ${artist.albumCount == 1 ? 'Album' : 'Albums'} · ${artist.trackCount} ${artist.trackCount == 1 ? 'Song' : 'Songs'}',
                onTap: () => onOpenArtist(artist),
              );
            }).toList(growable: false),
          ),
        ],
        if (quickPlaylists.isNotEmpty) ...[
          const SizedBox(height: PocketPodSpacing.space16),
          const SectionLabel(
            title: 'Playlists',
            padding: EdgeInsets.fromLTRB(6, 0, 6, 6),
          ),
          PocketPodGroupedCard(
            children: quickPlaylists.map((playlist) {
              return _SearchEntityRow(
                leading: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.chipBg,
                    borderRadius: BorderRadius.circular(PocketPodRadii.sm),
                  ),
                  child: Icon(
                    Icons.queue_music_rounded,
                    size: 18,
                    color: colors.chipText,
                  ),
                ),
                title: playlist.name,
                subtitle:
                    '${playlist.trackCount} ${playlist.trackCount == 1 ? 'Song' : 'Songs'}',
                onTap: () => onOpenPlaylist(playlist),
              );
            }).toList(growable: false),
          ),
        ],
      ],
    );
  }
}
