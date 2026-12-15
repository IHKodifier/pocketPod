import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final _placeholderRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const _PocketPodPlaceholderScreen(),
    ),
  ],
);

/// Root application widget for PocketPod.
class PocketPodApp extends ConsumerWidget {
  const PocketPodApp({super.key, this.routerConfig});

  final RouterConfig<Object>? routerConfig;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'PocketPod',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF015DE6),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF058CF5),
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      routerConfig: routerConfig ?? _placeholderRouter,
    );
  }
}

class _PocketPodPlaceholderScreen extends StatelessWidget {
  const _PocketPodPlaceholderScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Text('PocketPod'),
      ),
    );
  }
}
