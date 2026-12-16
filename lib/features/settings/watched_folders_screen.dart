import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contracts/contracts.dart';
import '../../core/models/models.dart';
import '../../core/providers/app_providers.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/demo/demo.dart';

/// Watched Folders management screen matching Stitch `Watched Folders 2026`.
///
/// Allows picking local directories from internal storage, SD card, or USB OTG,
/// triggering full or single-folder library scans with live progress feedback,
/// toggling watched folders on/off, and removing folders with confirmation.
class WatchedFoldersScreen extends ConsumerStatefulWidget {
  const WatchedFoldersScreen({super.key});

  @override
  ConsumerState<WatchedFoldersScreen> createState() =>
      _WatchedFoldersScreenState();
}

class _WatchedFoldersScreenState extends ConsumerState<WatchedFoldersScreen> {
  bool _isPickingFolder = false;

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/settings');
      }
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _pushRoute(BuildContext context, String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(route);
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleAddFolder() async {
    if (_isPickingFolder) return;
    setState(() => _isPickingFolder = true);

    try {
      final scanner = ref.read(libraryScannerProvider);
      final repo = ref.read(libraryRepositoryProvider);

      var hasPermission = await scanner.hasStoragePermission();
      if (!hasPermission) {
        hasPermission = await scanner.requestStoragePermission();
      }
      if (!hasPermission) {
        _showSnackBar(
          'Storage permission denied. Allow audio/storage access in system settings to add folders.',
        );
        return;
      }

      final added = await scanner.pickAndAddFolder();
      if (added == null) {
        _showSnackBar('Folder selection cancelled.');
        return;
      }

      // Ensure persisted folder is reflected immediately in repository & UI.
      final persisted = await repo.upsertWatchedFolder(added);
      if (mounted) {
        ref.read(libraryRevisionProvider.notifier).state++;
      }

      final result = await scanner.scanFolder(persisted);
      if (mounted) {
        ref.read(libraryRevisionProvider.notifier).state++;
      }

      if (result.hasErrors && result.tracksFound == 0) {
        _showSnackBar(result.errors.first);
      } else {
        final trackWord = result.tracksFound == 1 ? 'track' : 'tracks';
        final playlistSuffix = result.playlistsImported > 0
            ? ' · ${result.playlistsImported} ${result.playlistsImported == 1 ? 'playlist' : 'playlists'}'
            : '';
        _showSnackBar(
          'Added ${persisted.displayName} · ${_formatCount(result.tracksFound)} $trackWord indexed$playlistSuffix',
        );
      }
    } catch (error) {
      _showSnackBar('Unable to add folder: $error');
    } finally {
      if (mounted) {
        setState(() => _isPickingFolder = false);
      }
    }
  }

  Future<void> _handleRescanAll(List<WatchedFolder> folders) async {
    final currentProgress =
        ref.read(scanProgressProvider).valueOrNull ?? const ScanProgress.idle();
    if (currentProgress.isScanning) return;

    if (folders.isEmpty) {
      _showSnackBar('Add a music folder first to scan for tracks.');
      return;
    }

    final enabledCount = folders.where((f) => f.isEnabled).length;
    if (enabledCount == 0) {
      _showSnackBar('Enable at least one watched folder to rescan.');
      return;
    }

    try {
      final scanner = ref.read(libraryScannerProvider);
      final result = await scanner.scanAllWatchedFolders();
      if (mounted) {
        ref.read(libraryRevisionProvider.notifier).state++;
      }

      if (result.hasErrors && result.tracksFound == 0) {
        _showSnackBar(result.errors.first);
      } else {
        final trackWord = result.tracksFound == 1 ? 'track' : 'tracks';
        final folderWord = result.foldersScanned == 1 ? 'folder' : 'folders';
        _showSnackBar(
          'Rescan complete · ${_formatCount(result.tracksFound)} $trackWord across ${result.foldersScanned} $folderWord',
        );
      }
    } catch (error) {
      _showSnackBar('Scan failed: $error');
    }
  }

  Future<void> _handleToggleFolder(WatchedFolder folder, bool enabled) async {
    try {
      await ref
          .read(libraryRepositoryProvider)
          .setWatchedFolderEnabled(folder.id, enabled);
      if (mounted) {
        ref.read(libraryRevisionProvider.notifier).state++;
      }
    } catch (error) {
      _showSnackBar('Could not update folder: $error');
    }
  }

  Future<void> _confirmRemoveFolder(WatchedFolder folder) async {
    final colors = context.pocketPodColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove Watched Folder?'),
          content: Text(
            'Remove "${folder.displayName}" from PocketPod? Indexed tracks from this folder will be cleared from your library. Your audio files on storage will not be deleted.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colors.statusDanger,
                foregroundColor: PocketPodPalette.pureWhite,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      final repo = ref.read(libraryRepositoryProvider);
      await repo.removeWatchedFolder(folder.id);

      // Keep Settings Hub's Demo Library toggle synced when the user removes
      // the last demo watched folder without deleting any real user folders.
      final remainingFolders = await repo.getWatchedFolders();
      final hasRemainingDemoFolder = remainingFolders.any(
        (f) => DemoLibrarySeeder.demoFolderIds.contains(f.id),
      );
      if (!hasRemainingDemoFolder &&
          ref.read(settingsControllerProvider).demoLibraryEnabled) {
        await ref
            .read(settingsControllerProvider.notifier)
            .setDemoLibraryEnabled(false);
      }

      if (mounted) {
        ref.read(libraryRevisionProvider.notifier).state++;
      }
      _showSnackBar('Removed ${folder.displayName}');
    } catch (error) {
      _showSnackBar('Could not remove folder: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final foldersAsync = ref.watch(watchedFoldersProvider);
    final scanProgress =
        ref.watch(scanProgressProvider).valueOrNull ?? const ScanProgress.idle();
    final settings = ref.watch(settingsControllerProvider);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final folders = foldersAsync.valueOrNull ?? const <WatchedFolder>[];
    final activeFolders = folders.where((f) => f.isEnabled);
    final activeCount = activeFolders.length;
    final indexedTracks = activeFolders.fold<int>(
      0,
      (sum, f) => sum + f.trackCount,
    );
    final latestScanMs = folders
        .map((f) => f.lastScannedMs)
        .whereType<int>()
        .fold<int?>(
          null,
          (latest, ms) => (latest == null || ms > latest) ? ms : latest,
        );

    final trackWord = indexedTracks == 1 ? 'track' : 'tracks';
    final summaryLine =
        '$activeCount active · ${_formatCount(indexedTracks)} $trackWord indexed';

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        onBack: () => _handleBack(context),
        backLabel: 'Settings',
        showThemeToggle: true,
        showNowPlaying: true,
        onNowPlayingTap: () => _pushRoute(context, '/now-playing'),
        title: 'Watched Folders',
        subtitle: 'Auto-indexes music dropped via USB or SD card',
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          PocketPodSpacing.space16,
          PocketPodSpacing.space14,
          PocketPodSpacing.space16,
          PocketPodSpacing.space16 + bottomInset,
        ),
        children: [
          // Header storage summary + Add Folder & Rescan All controls
          PocketPodCard(
            borderRadius: PocketPodRadii.cardLg,
            padding: const EdgeInsets.all(PocketPodSpacing.space14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${_formatCount(indexedTracks)} ${indexedTracks == 1 ? 'Track' : 'Tracks'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: PocketPodTypography.cardTitleLarge(
                                    color: colors.textPrimary,
                                    weight: FontWeight.w700,
                                    tabular: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: PocketPodSpacing.space8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.badgeBg,
                                  borderRadius: BorderRadius.circular(
                                    PocketPodRadii.full,
                                  ),
                                ),
                                child: Text(
                                  '$activeCount active',
                                  style: PocketPodTypography.microLabel(
                                    color: colors.badgeText,
                                    weight: FontWeight.w600,
                                    tabular: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            latestScanMs != null
                                ? '$summaryLine · ${_formatLastScanned(latestScanMs)}'
                                : summaryLine,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PocketPodSpacing.space12),
                Wrap(
                  spacing: PocketPodSpacing.space8,
                  runSpacing: PocketPodSpacing.space8,
                  children: [
                    PocketPodChip(
                      label: '+ Add Folder',
                      leadingIcon: Icons.create_new_folder_outlined,
                      primary: true,
                      height: 36,
                      horizontalPadding: 14,
                      iconSize: 16,
                      fontSize: 12,
                      tooltip: 'Add a local music folder',
                      onTap: _isPickingFolder ? null : _handleAddFolder,
                    ),
                    PocketPodChip(
                      label: scanProgress.isScanning
                          ? 'Scanning…'
                          : 'Rescan All',
                      leadingWidget: _SpinningSyncIcon(
                        spinning: scanProgress.isScanning,
                        color: colors.chipText,
                        size: 16,
                      ),
                      height: 36,
                      horizontalPadding: 14,
                      fontSize: 12,
                      tooltip: 'Rescan all active watched folders',
                      onTap: scanProgress.isScanning
                          ? null
                          : () => _handleRescanAll(folders),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Live scan progress indicator card
          if (scanProgress.isScanning) ...[
            const SizedBox(height: PocketPodSpacing.space12),
            _ScanProgressCard(
              progress: scanProgress,
              onCancel: () => ref.read(libraryScannerProvider).cancelScan(),
            ),
          ],

          const SizedBox(height: PocketPodSpacing.space16),

          // Storage Locations list or empty state
          SectionLabel(
            title: 'Storage Locations',
            trailingText: folders.isEmpty ? null : 'Tap switch to pause',
          ),
          foldersAsync.when(
            loading: () => PocketPodCard(
              borderRadius: PocketPodRadii.cardLg,
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: colors.brandBlueStart,
                  ),
                ),
              ),
            ),
            error: (error, _) => PocketPodCard(
              borderRadius: PocketPodRadii.cardLg,
              padding: const EdgeInsets.all(PocketPodSpacing.space16),
              child: Column(
                children: [
                  Text(
                    'Could not load watched folders',
                    style: PocketPodTypography.bodyMedium(
                      color: colors.textPrimary,
                      weight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: PocketPodSpacing.space4),
                  Text(
                    '$error',
                    textAlign: TextAlign.center,
                    style: PocketPodTypography.captionMeta(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: PocketPodSpacing.space12),
                  PocketPodChip(
                    label: 'Retry',
                    leadingIcon: Icons.refresh_rounded,
                    onTap: () => ref.invalidate(watchedFoldersProvider),
                  ),
                ],
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return _EmptyFoldersCard(
                  isBusy: _isPickingFolder,
                  onAddFolder: _handleAddFolder,
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    _WatchedFolderCard(
                      folder: items[i],
                      onToggle: (enabled) =>
                          _handleToggleFolder(items[i], enabled),
                      onDelete: () => _confirmRemoveFolder(items[i]),
                    ),
                    if (i < items.length - 1)
                      const SizedBox(height: PocketPodSpacing.space10),
                  ],
                ],
              );
            },
          ),

          const SizedBox(height: PocketPodSpacing.space16),

          // Sync Rules section (synced with Settings Hub usbSdAutoScan)
          const SectionLabel(title: 'Sync Rules'),
          PocketPodGroupedCard(
            children: [
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () => ref
                      .read(settingsControllerProvider.notifier)
                      .setUsbSdAutoScan(!settings.usbSdAutoScan),
                  splashColor: colors.accentText.withValues(alpha: 0.08),
                  highlightColor:
                      colors.elevatedSurface.withValues(alpha: 0.55),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PocketPodSpacing.space14,
                      vertical: 11,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Auto-scan on USB / MTP drop',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.bodyMedium(
                                  color: colors.textPrimary,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: PocketPodSpacing.space2),
                              Text(
                                'Detect new files from laptop immediately',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PocketPodTypography.microLabel(
                                  color: colors.textSecondary,
                                  weight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: PocketPodSpacing.space8),
                        PocketPodSwitch(
                          value: settings.usbSdAutoScan,
                          semanticLabel: 'Auto-scan on USB / MTP drop',
                          onChanged: (value) => ref
                              .read(settingsControllerProvider.notifier)
                              .setUsbSdAutoScan(value),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space16),

          // Footer hint
          Center(
            child: Padding(
              padding: const EdgeInsets.only(
                top: PocketPodSpacing.space2,
                bottom: PocketPodSpacing.space8,
              ),
              child: Text(
                'Drag & drop audio files into any active folder via USB',
                textAlign: TextAlign.center,
                style: PocketPodTypography.microLabel(
                  color: colors.textSecondary,
                  weight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanProgressCard extends StatelessWidget {
  const _ScanProgressCard({
    required this.progress,
    required this.onCancel,
  });

  final ScanProgress progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final hasTotals = progress.totalFiles > 0;
    final counterLabel = hasTotals
        ? '${_formatCount(progress.scannedFiles)} / ${_formatCount(progress.totalFiles)}'
        : 'Discovering files…';

    return PocketPodCard(
      borderRadius: PocketPodRadii.cardLg,
      padding: const EdgeInsets.all(PocketPodSpacing.space14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _SpinningSyncIcon(
                spinning: true,
                color: colors.brandBlueStart,
                size: 18,
              ),
              const SizedBox(width: PocketPodSpacing.space8),
              Expanded(
                child: Text(
                  'Scanning Library…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.bodyMedium(
                    color: colors.textPrimary,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                counterLabel,
                style: PocketPodTypography.captionMeta(
                  color: colors.accentText,
                  weight: FontWeight.w600,
                  tabular: true,
                ),
              ),
              const SizedBox(width: PocketPodSpacing.space8),
              PocketPodChip(
                label: 'Stop',
                height: 26,
                horizontalPadding: 10,
                fontSize: 11,
                onTap: onCancel,
              ),
            ],
          ),
          if (progress.currentFolder != null &&
              progress.currentFolder!.isNotEmpty) ...[
            const SizedBox(height: PocketPodSpacing.space6),
            Text(
              progress.currentFolder!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PocketPodTypography.captionMeta(
                color: colors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: PocketPodSpacing.space10),
          ClipRRect(
            borderRadius: BorderRadius.circular(PocketPodRadii.full),
            child: SizedBox(
              height: 6,
              child: hasTotals
                  ? LayoutBuilder(
                      builder: (context, constraints) {
                        final fillWidth =
                            constraints.maxWidth * progress.fraction;
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(color: colors.sliderTrackBg),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: AnimatedContainer(
                                duration: PocketPodMotion.rowSelection,
                                curve: PocketPodMotion.pressCurve,
                                width: fillWidth,
                                decoration: const BoxDecoration(
                                  gradient: kPocketPodScrubberGradient,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    )
                  : LinearProgressIndicator(
                      backgroundColor: colors.sliderTrackBg,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        colors.brandBlueStart,
                      ),
                    ),
            ),
          ),
          if (progress.addedTracks > 0 || progress.importedPlaylists > 0) ...[
            const SizedBox(height: PocketPodSpacing.space6),
            Text(
              progress.importedPlaylists > 0
                  ? '${_formatCount(progress.addedTracks)} tracks indexed · ${progress.importedPlaylists} playlists imported'
                  : '${_formatCount(progress.addedTracks)} tracks indexed',
              style: PocketPodTypography.microLabel(
                color: colors.textSecondary,
                tabular: true,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WatchedFolderCard extends StatelessWidget {
  const _WatchedFolderCard({
    required this.folder,
    required this.onToggle,
    required this.onDelete,
  });

  final WatchedFolder folder;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final isInternal = folder.storageType == FolderStorageType.internal;

    final iconData = switch (folder.storageType) {
      FolderStorageType.internal => Icons.smartphone_rounded,
      FolderStorageType.sdCard => Icons.sd_card_outlined,
      FolderStorageType.usb => Icons.usb_rounded,
    };

    final iconGradient = !folder.isEnabled
        ? PocketPodSwatches.smokedCharcoal
        : switch (folder.storageType) {
            FolderStorageType.internal => PocketPodSwatches.appleBlue,
            FolderStorageType.sdCard => PocketPodSwatches.steelBlue,
            FolderStorageType.usb => PocketPodSwatches.deepSlate,
          };

    final storageLabel = switch (folder.storageType) {
      FolderStorageType.internal => 'Internal',
      FolderStorageType.sdCard => 'SD Card',
      FolderStorageType.usb => 'USB OTG',
    };

    final trackWord = folder.trackCount == 1 ? 'track' : 'tracks';
    final statusText = folder.isEnabled
        ? '${_formatCount(folder.trackCount)} $trackWord · ${_formatLastScanned(folder.lastScannedMs)}'
        : 'Paused · ${_formatCount(folder.trackCount)} $trackWord';

    return PocketPodCard(
      borderRadius: PocketPodRadii.card,
      padding: const EdgeInsets.symmetric(
        horizontal: PocketPodSpacing.space14,
        vertical: PocketPodSpacing.space12,
      ),
      onLongPress: onDelete,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AnimatedOpacity(
            duration: PocketPodMotion.rowSelection,
            opacity: folder.isEnabled ? 1.0 : 0.65,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: iconGradient,
                borderRadius: BorderRadius.circular(PocketPodRadii.lg),
              ),
              child: Icon(
                iconData,
                size: 20,
                color: PocketPodPalette.pureWhite,
              ),
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        folder.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PocketPodTypography.trackRowTitle(
                          color: folder.isEnabled
                              ? colors.textPrimary
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: PocketPodSpacing.space6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isInternal ? colors.badgeBg : colors.sdBadgeBg,
                        borderRadius: BorderRadius.circular(
                          PocketPodRadii.full,
                        ),
                      ),
                      child: Text(
                        storageLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: PocketPodTypography.tinyBadge(
                          color: isInternal
                              ? colors.badgeText
                              : colors.sdBadgeText,
                          weight: FontWeight.w600,
                          letterSpacing: 0.1,
                          tabular: false,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PocketPodSpacing.space2),
                Text(
                  folder.path,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.subCaption(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PocketPodTypography.captionMeta(
                    color: colors.textSecondary,
                    tabular: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: PocketPodSpacing.space8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PocketPodSwitch(
                value: folder.isEnabled,
                semanticLabel: 'Enable ${folder.displayName}',
                onChanged: onToggle,
              ),
              const SizedBox(width: PocketPodSpacing.space6),
              PocketPodChip.icon(
                icon: Icons.delete_outline_rounded,
                size: 32,
                iconSize: 17,
                tooltip: 'Remove folder',
                onTap: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyFoldersCard extends StatelessWidget {
  const _EmptyFoldersCard({
    required this.isBusy,
    required this.onAddFolder,
  });

  final bool isBusy;
  final VoidCallback onAddFolder;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return PocketPodCard(
      borderRadius: PocketPodRadii.cardLg,
      padding: const EdgeInsets.symmetric(
        horizontal: PocketPodSpacing.space20,
        vertical: 28,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: PocketPodSwatches.appleBlue,
              borderRadius: BorderRadius.circular(PocketPodRadii.cardSm),
              boxShadow: PocketPodShadows.appleBluePill,
            ),
            child: const Icon(
              Icons.folder_open_rounded,
              size: 26,
              color: PocketPodPalette.pureWhite,
            ),
          ),
          const SizedBox(height: PocketPodSpacing.space14),
          Text(
            'No Watched Folders Yet',
            textAlign: TextAlign.center,
            style: PocketPodTypography.cardTitleLarge(
              color: colors.textPrimary,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: PocketPodSpacing.space6),
          Text(
            'Add a folder from internal storage, SD card, or USB OTG to index your local FLAC, MP3, WAV, and M4A tracks.',
            textAlign: TextAlign.center,
            style: PocketPodTypography.captionMeta(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: PocketPodSpacing.space16),
          PocketPodChip(
            label: 'Add Folder',
            leadingIcon: Icons.create_new_folder_outlined,
            primary: true,
            height: 38,
            horizontalPadding: 18,
            iconSize: 17,
            fontSize: 13,
            onTap: isBusy ? null : onAddFolder,
          ),
        ],
      ),
    );
  }
}

class _SpinningSyncIcon extends StatefulWidget {
  const _SpinningSyncIcon({
    required this.spinning,
    required this.color,
    required this.size,
  });

  final bool spinning;
  final Color color;
  final double size;

  @override
  State<_SpinningSyncIcon> createState() => _SpinningSyncIconState();
}

class _SpinningSyncIconState extends State<_SpinningSyncIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    if (widget.spinning) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _SpinningSyncIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning && !oldWidget.spinning) {
      _controller.repeat();
    } else if (!widget.spinning && oldWidget.spinning) {
      _controller
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Icon(
        Icons.sync_rounded,
        size: widget.size,
        color: widget.color,
      ),
    );
  }
}

String _formatLastScanned(int? lastScannedMs) {
  if (lastScannedMs == null) return 'Not scanned yet';
  final scannedAt = DateTime.fromMillisecondsSinceEpoch(lastScannedMs);
  final diff = DateTime.now().difference(scannedAt);
  if (diff.isNegative || diff.inMinutes < 1) {
    return 'Synced just now';
  }
  if (diff.inMinutes < 60) {
    return 'Synced ${diff.inMinutes}m ago';
  }
  if (diff.inHours < 24) {
    return 'Synced ${diff.inHours}h ago';
  }
  if (diff.inDays < 7) {
    return 'Synced ${diff.inDays}d ago';
  }
  final month = scannedAt.month.toString().padLeft(2, '0');
  final day = scannedAt.day.toString().padLeft(2, '0');
  return 'Synced ${scannedAt.year}-$month-$day';
}

String _formatCount(int value) {
  final raw = value.toString();
  if (raw.length <= 3) return raw;
  final buffer = StringBuffer();
  final firstGroup = raw.length % 3;
  if (firstGroup > 0) {
    buffer.write(raw.substring(0, firstGroup));
    if (firstGroup < raw.length) buffer.write(',');
  }
  for (var i = firstGroup; i < raw.length; i += 3) {
    buffer.write(raw.substring(i, i + 3));
    if (i + 3 < raw.length) buffer.write(',');
  }
  return buffer.toString();
}
