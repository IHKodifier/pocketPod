import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/providers/app_providers.dart';
import 'core/router/router.dart';
import 'core/theme/theme.dart';

/// Root application widget for PocketPod.
///
/// Supports passing a custom [routerConfig], [initialLocation], or
/// [navigatorObservers] for focused widget tests while defaulting to
/// [appRouterProvider] in production.
class PocketPodApp extends ConsumerStatefulWidget {
  const PocketPodApp({
    super.key,
    this.routerConfig,
    this.initialLocation,
    this.navigatorObservers,
  });

  final RouterConfig<Object>? routerConfig;
  final String? initialLocation;
  final List<NavigatorObserver>? navigatorObservers;

  @override
  ConsumerState<PocketPodApp> createState() => _PocketPodAppState();
}

class _PocketPodAppState extends ConsumerState<PocketPodApp> {
  GoRouter? _localRouter;

  @override
  void initState() {
    super.initState();
    _initLocalRouterIfNeeded();
  }

  @override
  void didUpdateWidget(covariant PocketPodApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialLocation != widget.initialLocation ||
        oldWidget.routerConfig != widget.routerConfig) {
      _localRouter?.dispose();
      _localRouter = null;
      _initLocalRouterIfNeeded();
    }
  }

  void _initLocalRouterIfNeeded() {
    if (widget.routerConfig == null &&
        (widget.initialLocation != null || widget.navigatorObservers != null)) {
      _localRouter = createPocketPodRouter(
        initialLocation: widget.initialLocation ?? '/artists',
        observers: widget.navigatorObservers,
      );
    }
  }

  @override
  void dispose() {
    _localRouter?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final effectiveRouter =
        widget.routerConfig ?? _localRouter ?? ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'PocketPod',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: effectiveRouter,
    );
  }
}
