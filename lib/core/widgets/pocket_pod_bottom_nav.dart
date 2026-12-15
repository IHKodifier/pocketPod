import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Audio-only v1 root library tabs matching Stitch Bottom Navigation Bar.
enum PocketPodNavTab {
  playlists,
  artists,
  songs,
  albums,
}

@immutable
class _NavDestinationSpec {
  const _NavDestinationSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_NavDestinationSpec> _kDestinations = [
  _NavDestinationSpec(
    label: 'Playlists',
    icon: Icons.queue_music_rounded,
    selectedIcon: Icons.queue_music_rounded,
  ),
  _NavDestinationSpec(
    label: 'Artists',
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
  ),
  _NavDestinationSpec(
    label: 'Songs',
    icon: Icons.music_note_rounded,
    selectedIcon: Icons.music_note_rounded,
  ),
  _NavDestinationSpec(
    label: 'Albums',
    icon: Icons.album_outlined,
    selectedIcon: Icons.album_rounded,
  ),
];

/// Exact 4-tab Material 3 Bottom Navigation Bar (`Playlists`, `Artists`,
/// `Songs`, `Albums`) matching DESIGN_SYSTEM.md §5.4.
class PocketPodBottomNav extends StatelessWidget {
  const PocketPodBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  static const EdgeInsets _kBarPadding = EdgeInsets.fromLTRB(8, 8, 8, 6);

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return RepaintBoundary(
      child: AnimatedContainer(
        duration: PocketPodMotion.themeCrossfade,
        curve: PocketPodMotion.standardCurve,
        decoration: BoxDecoration(
          color: colors.navBg,
          border: Border(
            top: BorderSide(color: colors.navBorder, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: _kBarPadding,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(_kDestinations.length, (index) {
                return _BottomNavItem(
                  item: _kDestinations[index],
                  isSelected: index == selectedIndex,
                  colors: colors,
                  onTap: () => onDestinationSelected(index),
                );
              }, growable: false),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.item,
    required this.isSelected,
    required this.colors,
    required this.onTap,
  });

  static const BorderRadius _kPillRadius = BorderRadius.all(
    Radius.circular(PocketPodRadii.full),
  );
  static const SizedBox _kLabelGap = SizedBox(height: 3);

  final _NavDestinationSpec item;
  final bool isSelected;
  final PocketPodColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        selected: isSelected,
        button: true,
        label: item.label,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: PocketPodMotion.rowSelection,
                curve: PocketPodMotion.pressCurve,
                width: 56,
                height: 28,
                decoration: BoxDecoration(
                  color: isSelected
                      ? colors.navActivePillBg
                      : Colors.transparent,
                  borderRadius: _kPillRadius,
                ),
                child: Icon(
                  isSelected ? item.selectedIcon : item.icon,
                  size: 20,
                  color: isSelected
                      ? colors.navActivePillIcon
                      : colors.textSecondary,
                ),
              ),
              _kLabelGap,
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PocketPodTypography.microLabel(
                  color: isSelected ? colors.textPrimary : colors.textSecondary,
                  weight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
