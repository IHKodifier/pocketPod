import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/library/library.dart';
import '../../features/player/player.dart';
import '../../features/playlists/playlists.dart';
import '../../features/search/search.dart';
import '../../features/settings/settings.dart';
import '../providers/app_providers.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';

const List<String> _kTabRootPaths = [
  '/playlists',
  '/artists',
  '/songs',
  '/albums',
];

String _decodePathParam(String? raw) {
  if (raw == null) return '';
  try {
    return Uri.decodeComponent(raw);
  } catch (_) {
    return raw;
  }
}

/// Creates a fresh PocketPod [GoRouter] with isolated navigator keys so
/// production and widget tests can instantiate routers cleanly with any
/// [initialLocation].
GoRouter createPocketPodRouter({
  String initialLocation = '/artists',
  List<NavigatorObserver>? observers,
}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final playlistsNavigatorKey =
      GlobalKey<NavigatorState>(debugLabel: 'playlists');
  final artistsNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'artists');
  final songsNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'songs');
  final albumsNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'albums');

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    observers: observers,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            _PocketPodShell(navigationShell: navigationShell),
        branches: [
          // Branch 0 — Playlists
          StatefulShellBranch(
            navigatorKey: playlistsNavigatorKey,
            routes: [
              GoRoute(
                path: '/playlists',
                builder: (context, state) => const PlaylistsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => _PocketPodDetailShell(
                      activeTabIndex: 0,
                      child: PlaylistDetailScreen(
                        playlistId: _decodePathParam(state.pathParameters['id']),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Branch 1 — Artists (default initial tab)
          StatefulShellBranch(
            navigatorKey: artistsNavigatorKey,
            routes: [
              GoRoute(
                path: '/artists',
                builder: (context, state) => const ArtistsScreen(),
                routes: [
                  GoRoute(
                    path: ':name',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => _PocketPodDetailShell(
                      activeTabIndex: 1,
                      child: ArtistDetailScreen(
                        artistName:
                            _decodePathParam(state.pathParameters['name']),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // Branch 2 — Songs (A–Z)
          StatefulShellBranch(
            navigatorKey: songsNavigatorKey,
            routes: [
              GoRoute(
                path: '/songs',
                builder: (context, state) => const SongsListScreen(),
              ),
            ],
          ),

          // Branch 3 — Albums Grid
          StatefulShellBranch(
            navigatorKey: albumsNavigatorKey,
            routes: [
              GoRoute(
                path: '/albums',
                builder: (context, state) => const AlbumsGridScreen(),
                routes: [
                  GoRoute(
                    path: ':artist/:album',
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => _PocketPodDetailShell(
                      activeTabIndex: 3,
                      child: AlbumDetailScreen(
                        artistName:
                            _decodePathParam(state.pathParameters['artist']),
                        albumName:
                            _decodePathParam(state.pathParameters['album']),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Global Search Results (outside bottom nav bar, keeps Mini-Player when idle)
      GoRoute(
        path: '/search',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const _PocketPodMiniPlayerShell(
          child: SearchResultsScreen(),
        ),
      ),

      // Now Playing (immersive full-screen slide-up modal)
      GoRoute(
        path: '/now-playing',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          transitionDuration: const Duration(milliseconds: 280),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          child: const NowPlayingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
        ),
      ),

      // Up Next Queue (already renders its own Active Now Playing card & dock)
      GoRoute(
        path: '/queue',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const UpNextQueueScreen(),
      ),

      // 5-Band Hardware Equalizer (with persistent Mini-Player when active)
      GoRoute(
        path: '/equalizer',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const _PocketPodMiniPlayerShell(
          child: EqualizerScreen(),
        ),
      ),

      // Settings Hub, Watched Folders & About (with persistent Mini-Player when active)
      GoRoute(
        path: '/settings',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const _PocketPodMiniPlayerShell(
          child: SettingsHubScreen(),
        ),
        routes: [
          GoRoute(
            path: 'folders',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => const _PocketPodMiniPlayerShell(
              child: WatchedFoldersScreen(),
            ),
          ),
          GoRoute(
            path: 'about',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => const _PocketPodMiniPlayerShell(
              child: AboutScreen(),
            ),
          ),
        ],
      ),
    ],
  );
}

/// Default app-wide [GoRouter] provider; can be overridden in widget tests.
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = createPocketPodRouter();
  ref.onDispose(router.dispose);
  return router;
});

/// Persistent 4-tab shell wrapping the active library branch with our frosted
/// floating [MiniPlayerBar] stacked directly above [PocketPodBottomNav].
class _PocketPodShell extends ConsumerWidget {
  const _PocketPodShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final hasTrack = ref.watch(
      currentPlaybackStateProvider.select((s) => s.hasTrack),
    );

    return Scaffold(
      backgroundColor: colors.canvas,
      body: Column(
        children: [
          Expanded(child: navigationShell),
          if (hasTrack) const _ConnectedMiniPlayer(),
        ],
      ),
      bottomNavigationBar: PocketPodBottomNav(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}

/// Wrapper for pushed detail screens (`ArtistDetailScreen`, `AlbumDetailScreen`,
/// `PlaylistDetailScreen`) preserving the persistent [MiniPlayerBar] and
/// [PocketPodBottomNav] even when pushed from Search or Now Playing.
class _PocketPodDetailShell extends ConsumerWidget {
  const _PocketPodDetailShell({
    required this.activeTabIndex,
    required this.child,
  });

  final int activeTabIndex;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final hasTrack = ref.watch(
      currentPlaybackStateProvider.select((s) => s.hasTrack),
    );

    return Scaffold(
      backgroundColor: colors.canvas,
      body: Column(
        children: [
          Expanded(child: child),
          if (hasTrack) const _ConnectedMiniPlayer(),
        ],
      ),
      bottomNavigationBar: PocketPodBottomNav(
        selectedIndex: activeTabIndex,
        onDestinationSelected: (index) {
          context.go(_kTabRootPaths[index]);
        },
      ),
    );
  }
}

/// Persistent shell for utility screens (`SearchResultsScreen`,
/// `SettingsHubScreen`, `WatchedFoldersScreen`, `EqualizerScreen`) keeping the
/// compact floating [MiniPlayerBar] accessible at the bottom whenever a track
/// is loaded and the soft keyboard is closed.
class _PocketPodMiniPlayerShell extends ConsumerWidget {
  const _PocketPodMiniPlayerShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final hasTrack = ref.watch(
      currentPlaybackStateProvider.select((s) => s.hasTrack),
    );
    final keyboardHidden = MediaQuery.viewInsetsOf(context).bottom == 0;

    return Scaffold(
      backgroundColor: colors.canvas,
      body: Column(
        children: [
          Expanded(child: child),
          if (hasTrack && keyboardHidden)
            const SafeArea(
              top: false,
              child: _ConnectedMiniPlayer(),
            ),
        ],
      ),
    );
  }
}

class _ConnectedMiniPlayer extends ConsumerWidget {
  const _ConnectedMiniPlayer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.pocketPodColors;
    final (track, isPlaying, duration) = ref.watch(
      currentPlaybackStateProvider.select(
        (s) => (s.currentTrack, s.isPlaying, s.duration),
      ),
    );
    if (track == null) return const SizedBox.shrink();

    final effectiveDuration =
        duration.inMilliseconds > 0 ? duration : track.duration;
    final currentPosition = ref.read(currentPlaybackStateProvider).position;

    return ColoredBox(
      color: colors.canvas,
      child: MiniPlayerBar(
        track: track,
        isPlaying: isPlaying,
        position: currentPosition,
        duration: effectiveDuration,
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 8),
        onTap: () => context.push('/now-playing'),
        onTogglePlayPause: () =>
            ref.read(audioControllerProvider).togglePlayPause(),
        onSkipNext: () => ref.read(audioControllerProvider).skipToNext(),
        onSkipPrevious: () =>
            ref.read(audioControllerProvider).skipToPrevious(),
      ),
    );
  }
}
