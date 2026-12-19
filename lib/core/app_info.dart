/// Centralized release & attribution metadata for PocketPod.
///
/// Kept in sync with `pubspec.yaml` (`version: 1.3.0+3`).
abstract final class PocketPodAppInfo {
  static const String appName = 'PocketPod';
  static const String version = '1.3.0';
  static const int buildNumber = 3;
  static const String versionTag = 'v$version';
  static const String headerVersionLabel = '$appName · $versionTag';
  static const String tagline =
      'Classic iOS iPod simplicity, reimagined for Android in 2026.';

  static const String authorName = 'Ihtiram Khattak';
  static const String authorRole = 'Creator & Lead Developer · EnigmaTek Inc.';
  static const String authorInitials = 'IK';
  static const String authorEmail = 'EnigmaTek.inc@Gmail.com';
  static const String authorEmailUri = 'mailto:$authorEmail';

  static const String githubProfileDisplay = 'github.com/IHKodifier';
  static const String githubProfileUrl = 'https://github.com/IHKodifier';

  static const String repoDisplay = 'github.com/IHKodifier/pocketPod';
  static const String repoUrl = 'https://github.com/IHKodifier/pocketPod';
  static const String licenseUrl =
      'https://github.com/IHKodifier/pocketPod/blob/main/LICENSE';

  static const String licenseName = 'GNU GPL v3.0';
  static const String licenseBadge = 'GPLv3';
  static const String licenseSubtitle = 'Free & open-source copyleft software';

  static const String copyright = '© 2026 Ihtiram Khattak · EnigmaTek Inc.';

  static const String appIconAsset = 'assets/branding/pocketpod_icon.png';
  static const String authorAvatarAsset = 'assets/branding/author_avatar.png';
}
