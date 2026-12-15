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

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;

    return AnimatedContainer(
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
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(_kDestinations.length, (index) {
              final item = _kDestinations[index];
              final isSelected = index == selectedIndex;

              return Expanded(
                child: Semantics(
                  selected: isSelected,
                  button: true,
                  label: item.label,
                  child: GestureDetector(
                    onTap: () => onDestinationSelected(index),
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
                            borderRadius: BorderRadius.circular(
                              PocketPodRadii.full,
                            ),
                          ),
                          child: Icon(
                            isSelected ? item.selectedIcon : item.icon,
                            size: 20,
                            color: isSelected
                                ? colors.navActivePillIcon
                                : colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PocketPodTypography.microLabel(
                            color: isSelected
                                ? colors.textPrimary
                                : colors.textSecondary,
                            weight:
                                isSelected ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
