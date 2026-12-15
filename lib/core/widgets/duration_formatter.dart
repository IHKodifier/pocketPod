/// Formatting helpers for audio durations, remaining time, and summaries.
abstract final class DurationFormatter {
  /// Formats a [Duration] as `m:ss` or `h:mm:ss` (e.g. `2:14`, `1:04:08`).
  static String format(Duration duration) {
    final totalSeconds = duration.inSeconds.abs();
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final mm = minutes.toString().padLeft(2, '0');
      return '$hours:$mm:$ss';
    }
    return '$minutes:$ss';
  }

  /// Formats milliseconds as `m:ss` or `h:mm:ss`.
  static String formatMs(int milliseconds) =>
      format(Duration(milliseconds: milliseconds));

  /// Formats remaining duration with a leading minus sign (e.g. `-2:44`).
  static String formatRemaining(Duration position, Duration total) {
    final remainingMs = (total.inMilliseconds - position.inMilliseconds).clamp(
      0,
      total.inMilliseconds > 0 ? total.inMilliseconds : 0,
    );
    return '-${format(Duration(milliseconds: remainingMs))}';
  }

  /// Formats a collection duration summary (e.g. `24 mins`, `1 hr 12 mins`).
  static String formatSummary(Duration duration) {
    final totalMinutes = (duration.inSeconds / 60).round();
    if (totalMinutes < 1) {
      final secs = duration.inSeconds;
      return secs == 1 ? '1 sec' : '$secs secs';
    }
    if (totalMinutes < 60) {
      return totalMinutes == 1 ? '1 min' : '$totalMinutes mins';
    }
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;
    final hrLabel = hours == 1 ? '1 hr' : '$hours hrs';
    if (mins == 0) return hrLabel;
    final minLabel = mins == 1 ? '1 min' : '$mins mins';
    return '$hrLabel $minLabel';
  }
}
