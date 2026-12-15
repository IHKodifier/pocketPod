import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Uppercase Stitch section eyebrow (`ALBUMS`, `TOP RESULT`, `LIBRARY & STORAGE`)
/// with an optional right-side hint caption or interactive action link.
class SectionLabel extends StatelessWidget {
  const SectionLabel({
    super.key,
    required this.title,
    this.trailingText,
    this.actionLabel,
    this.onActionTap,
    this.padding = const EdgeInsets.fromLTRB(6, 0, 6, 6),
    this.uppercase = true,
  });

  final String title;
  final String? trailingText;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final EdgeInsetsGeometry padding;
  final bool uppercase;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final displayTitle = uppercase ? title.toUpperCase() : title;

    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              displayTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PocketPodTypography.sectionEyebrow(
                color: colors.textMuted,
              ),
            ),
          ),
          if (actionLabel != null && onActionTap != null)
            GestureDetector(
              onTap: onActionTap,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  actionLabel!,
                  style: PocketPodTypography.microLabel(
                    color: colors.accentText,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else if (trailingText != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(
                trailingText!,
                style: PocketPodTypography.microLabel(
                  color: colors.textSecondary,
                  weight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
