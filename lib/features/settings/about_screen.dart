import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/app_info.dart';
import '../../core/services/platform_bridge.dart';
import '../../core/theme/theme.dart';
import '../../core/widgets/widgets.dart';

/// PocketPod About screen matching the 2026 Stitch `About PocketPod`
/// Daylight & Smoked Charcoal designs, updated for v1.2.0 and GNU GPL v3.0.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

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

  Future<void> _openLinkOrCopy(
    BuildContext context, {
    required String url,
    required String copyFallbackText,
    required String label,
  }) async {
    final opened = await PocketPodPlatformBridge.openExternalUrl(url);
    if (opened || !context.mounted) return;

    await Clipboard.setData(ClipboardData(text: copyFallbackText));
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Copied $label to clipboard ($copyFallbackText)'),
        ),
      );
  }

  Future<void> _showLicenseSheet(BuildContext context) async {
    final colors = context.pocketPodColors;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              PocketPodSpacing.space16,
              PocketPodSpacing.space4,
              PocketPodSpacing.space16,
              PocketPodSpacing.space16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.chipBg,
                        borderRadius: BorderRadius.circular(PocketPodRadii.md),
                      ),
                      child: Icon(
                        Icons.gavel_rounded,
                        size: 20,
                        color: colors.chipText,
                      ),
                    ),
                    const SizedBox(width: PocketPodSpacing.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            PocketPodAppInfo.licenseName,
                            style: PocketPodTypography.cardTitleLarge(
                              color: colors.textPrimary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Copyleft Free Software License',
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PocketPodSpacing.space12),
                Text(
                  'PocketPod is free software licensed under the GNU General '
                  'Public License v3.0. You are free to run, study, share, and '
                  'modify the source code under the same copyleft terms.',
                  style: PocketPodTypography.bodyMedium(
                    color: colors.textSecondary,
                    weight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: PocketPodSpacing.space14),
                PocketPodGroupedCard(
                  showShadow: false,
                  children: [
                    _SheetActionRow(
                      icon: Icons.open_in_new_rounded,
                      title: 'View Full GPL v3.0 License',
                      subtitle: 'Open LICENSE on GitHub',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _openLinkOrCopy(
                          context,
                          url: PocketPodAppInfo.licenseUrl,
                          copyFallbackText: PocketPodAppInfo.licenseUrl,
                          label: 'license URL',
                        );
                      },
                    ),
                    _SheetActionRow(
                      icon: Icons.article_outlined,
                      title: 'Third-Party Open-Source Notices',
                      subtitle: 'Flutter & package attributions',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        showLicensePage(
                          context: context,
                          applicationName: PocketPodAppInfo.appName,
                          applicationVersion: PocketPodAppInfo.versionTag,
                          applicationLegalese: PocketPodAppInfo.copyright,
                          applicationIcon: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                PocketPodAppInfo.appIconAsset,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showPrivacySheet(BuildContext context) async {
    final colors = context.pocketPodColors;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              PocketPodSpacing.space16,
              PocketPodSpacing.space4,
              PocketPodSpacing.space16,
              PocketPodSpacing.space16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.chipBg,
                        borderRadius: BorderRadius.circular(PocketPodRadii.md),
                      ),
                      child: const Icon(
                        Icons.verified_user_rounded,
                        size: 20,
                        color: Color(0xFF10B981),
                      ),
                    ),
                    const SizedBox(width: PocketPodSpacing.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Offline & Private by Design',
                            style: PocketPodTypography.cardTitleLarge(
                              color: colors.textPrimary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Zero telemetry · No network permission',
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: PocketPodSpacing.space12),
                PocketPodGroupedCard(
                  showShadow: false,
                  children: const [
                    _PrivacyFactRow(
                      icon: Icons.wifi_off_rounded,
                      title: 'No Internet Access Required',
                      subtitle:
                          'PocketPod requests zero network permissions and never phones home.',
                    ),
                    _PrivacyFactRow(
                      icon: Icons.storage_rounded,
                      title: '100% On-Device Library',
                      subtitle:
                          'Your tracks, playlists, EQ curves, and play positions stay in local SQLite.',
                    ),
                    _PrivacyFactRow(
                      icon: Icons.person_off_outlined,
                      title: 'No Accounts or Ads',
                      subtitle:
                          'Zero trackers, zero analytics SDKs, and zero sign-in walls.',
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PocketPodScaffold(
      topBar: PocketPodTopBar(
        compact: true,
        pillBackButton: true,
        backLabel: 'Settings',
        onBack: () => _handleBack(context),
        title: 'About',
        showThemeToggle: true,
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          PocketPodSpacing.space16,
          PocketPodSpacing.space12,
          PocketPodSpacing.space16,
          PocketPodSpacing.space16 + bottomInset,
        ),
        children: [
          // App Identity Hero Card
          PocketPodCard(
            borderRadius: PocketPodRadii.artLg,
            padding: const EdgeInsets.symmetric(
              horizontal: PocketPodSpacing.space16,
              vertical: PocketPodSpacing.space14,
            ),
            child: Row(
              children: [
                _AppHeroIcon(),
                const SizedBox(width: PocketPodSpacing.space14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              PocketPodAppInfo.appName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PocketPodTypography.detailTitle(
                                color: colors.textPrimary,
                              ).copyWith(
                                fontSize: 20,
                                height: 1.2,
                                letterSpacing: -0.4,
                              ),
                            ),
                          ),
                          const SizedBox(width: PocketPodSpacing.space8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              gradient: colors.appleBlueGradient,
                              borderRadius: BorderRadius.circular(
                                PocketPodRadii.full,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x52015DE6),
                                  blurRadius: 10,
                                  spreadRadius: -3,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: const Text(
                              PocketPodAppInfo.versionTag,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: PocketPodPalette.pureWhite,
                                height: 1.2,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        PocketPodAppInfo.tagline,
                        style: PocketPodTypography.captionMeta(
                          color: colors.textSecondary,
                          weight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: PocketPodSpacing.space12),

          // Author Section
          const SectionLabel(title: 'Author'),
          PocketPodGroupedCard(
            borderRadius: 18,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: PocketPodSpacing.space14,
                  vertical: PocketPodSpacing.space12,
                ),
                child: Row(
                  children: [
                    _AuthorAvatar(),
                    const SizedBox(width: PocketPodSpacing.space12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            PocketPodAppInfo.authorName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.cardTitleLarge(
                              color: colors.textPrimary,
                              weight: FontWeight.w700,
                            ).copyWith(letterSpacing: -0.2),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            PocketPodAppInfo.authorRole,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: PocketPodTypography.captionMeta(
                              color: colors.textSecondary,
                              weight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _AboutLinkRow(
                icon: Icons.mail_outline_rounded,
                iconBg: colors.chipBg,
                iconColor: colors.brandBlueStart,
                eyebrow: 'Email',
                value: PocketPodAppInfo.authorEmail,
                trailing: Icon(
                  Icons.open_in_new_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onTap: () => _openLinkOrCopy(
                  context,
                  url: PocketPodAppInfo.authorEmailUri,
                  copyFallbackText: PocketPodAppInfo.authorEmail,
                  label: 'email address',
                ),
              ),
              _AboutLinkRow(
                icon: Icons.code_rounded,
                iconBg: colors.chipBg,
                iconColor: colors.chipText,
                eyebrow: 'GitHub Profile',
                value: PocketPodAppInfo.githubProfileDisplay,
                trailing: Icon(
                  Icons.open_in_new_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onTap: () => _openLinkOrCopy(
                  context,
                  url: PocketPodAppInfo.githubProfileUrl,
                  copyFallbackText: PocketPodAppInfo.githubProfileUrl,
                  label: 'GitHub profile URL',
                ),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space12),

          // Source & License Section
          const SectionLabel(title: 'Source & License'),
          PocketPodGroupedCard(
            borderRadius: 18,
            children: [
              _AboutLinkRow(
                icon: Icons.source_rounded,
                iconGradient: colors.appleBlueGradient,
                iconColor: PocketPodPalette.pureWhite,
                eyebrow: 'App Repository',
                value: PocketPodAppInfo.repoDisplay,
                trailing: Icon(
                  Icons.open_in_new_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onTap: () => _openLinkOrCopy(
                  context,
                  url: PocketPodAppInfo.repoUrl,
                  copyFallbackText: PocketPodAppInfo.repoUrl,
                  label: 'repository URL',
                ),
              ),
              _AboutInfoRow(
                icon: Icons.gavel_rounded,
                iconBg: colors.chipBg,
                iconColor: colors.chipText,
                title: PocketPodAppInfo.licenseName,
                subtitle: PocketPodAppInfo.licenseSubtitle,
                trailing: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.chipBg,
                    borderRadius: BorderRadius.circular(PocketPodRadii.full),
                  ),
                  child: Text(
                    PocketPodAppInfo.licenseBadge,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: colors.chipText,
                    ),
                  ),
                ),
                onTap: () => _showLicenseSheet(context),
              ),
              _AboutInfoRow(
                icon: Icons.verified_user_rounded,
                iconBg: colors.chipBg,
                iconColor: const Color(0xFF10B981),
                title: 'Offline & Private',
                subtitle: 'Zero analytics · 100% local playback',
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.textSecondary,
                ),
                onTap: () => _showPrivacySheet(context),
              ),
            ],
          ),

          const SizedBox(height: PocketPodSpacing.space14),

          // Footer Copyright
          Center(
            child: Padding(
              padding: const EdgeInsets.only(
                top: PocketPodSpacing.space2,
                bottom: PocketPodSpacing.space8,
              ),
              child: Text(
                PocketPodAppInfo.copyright,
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

class _AppHeroIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Container(
      width: 62,
      height: 62,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [
          BoxShadow(
            color: Color(0x280F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Image.asset(
          PocketPodAppInfo.appIconAsset,
          width: 62,
          height: 62,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => DecoratedBox(
            decoration: BoxDecoration(gradient: colors.appleBlueGradient),
            child: const Icon(
              Icons.music_note_rounded,
              size: 30,
              color: PocketPodPalette.pureWhite,
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthorAvatar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Container(
      width: 54,
      height: 54,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: colors.appleBlueGradient,
        boxShadow: const [
          BoxShadow(
            color: Color(0x52015DE6),
            blurRadius: 12,
            spreadRadius: -3,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          PocketPodAppInfo.authorAvatarAsset,
          width: 50,
          height: 50,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: const Color(0xFF1E293B),
            alignment: Alignment.center,
            child: const Text(
              PocketPodAppInfo.authorInitials,
              style: TextStyle(
                color: PocketPodPalette.pureWhite,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutLinkRow extends StatelessWidget {
  const _AboutLinkRow({
    required this.icon,
    required this.iconColor,
    required this.eyebrow,
    required this.value,
    required this.trailing,
    required this.onTap,
    this.iconBg,
    this.iconGradient,
  });

  final IconData icon;
  final Color? iconBg;
  final LinearGradient? iconGradient;
  final Color iconColor;
  final String eyebrow;
  final String value;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        splashColor: colors.accentText.withValues(alpha: 0.08),
        highlightColor: colors.elevatedSurface.withValues(alpha: 0.55),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PocketPodSpacing.space14,
            vertical: PocketPodSpacing.space10,
          ),
          child: Row(
            children: [
              _AboutRowBadge(
                icon: icon,
                bg: iconBg,
                gradient: iconGradient,
                iconColor: iconColor,
              ),
              const SizedBox(width: PocketPodSpacing.space10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      eyebrow,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.microLabel(
                        color: colors.textSecondary,
                        weight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PocketPodTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ).copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: PocketPodSpacing.space8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        splashColor: colors.accentText.withValues(alpha: 0.08),
        highlightColor: colors.elevatedSurface.withValues(alpha: 0.55),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PocketPodSpacing.space14,
            vertical: PocketPodSpacing.space10,
          ),
          child: Row(
            children: [
              _AboutRowBadge(
                icon: icon,
                bg: iconBg,
                iconColor: iconColor,
              ),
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
                      style: PocketPodTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ).copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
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
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutRowBadge extends StatelessWidget {
  const _AboutRowBadge({
    required this.icon,
    required this.iconColor,
    this.bg,
    this.gradient,
  });

  final IconData icon;
  final Color? bg;
  final LinearGradient? gradient;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: gradient == null ? bg : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 17, color: iconColor),
    );
  }
}

class _SheetActionRow extends StatelessWidget {
  const _SheetActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: PocketPodSpacing.space14,
            vertical: PocketPodSpacing.space12,
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: colors.accentText),
              const SizedBox(width: PocketPodSpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: PocketPodTypography.bodyMedium(
                        color: colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: PocketPodTypography.microLabel(
                        color: colors.textSecondary,
                        weight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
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

class _PrivacyFactRow extends StatelessWidget {
  const _PrivacyFactRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.pocketPodColors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: PocketPodSpacing.space14,
        vertical: PocketPodSpacing.space10,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: colors.accentText),
          ),
          const SizedBox(width: PocketPodSpacing.space10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: PocketPodTypography.bodyMedium(
                    color: colors.textPrimary,
                    weight: FontWeight.w600,
                  ).copyWith(fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: PocketPodTypography.microLabel(
                    color: colors.textSecondary,
                    weight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
