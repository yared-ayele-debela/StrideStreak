import 'package:flutter/foundation.dart';

/// Export dimensions for [StreakCardWidget].
/// Logical sizes are 360x640 and 360x360 so capturing at `pixelRatio: 3.0`
/// yields exact 1080x1920 (story) and 1080x1080 (square) PNG outputs.
enum ShareCardFormat {
  story(
    label: 'Story',
    resolutionLabel: '1080 × 1920',
    logicalWidth: 360,
    logicalHeight: 640,
  ),
  square(
    label: 'Square',
    resolutionLabel: '1080 × 1080',
    logicalWidth: 360,
    logicalHeight: 360,
  );

  const ShareCardFormat({
    required this.label,
    required this.resolutionLabel,
    required this.logicalWidth,
    required this.logicalHeight,
  });

  final String label;
  final String resolutionLabel;
  final double logicalWidth;
  final double logicalHeight;
}

/// Visual theme options for [StreakCardWidget].
enum ShareCardTheme {
  green('Stride Green'),
  orange('Flame Orange'),
  dark('Midnight Dark');

  const ShareCardTheme(this.label);

  final String label;
}

/// Supported milestone day triggers for the "Share your milestone" sheet.
const List<int> kShareableMilestones = [7, 30, 100];

@immutable
class ShareCardPayload {
  const ShareCardPayload({
    required this.username,
    required this.streakDays,
    required this.weeklySteps,
    this.avatarBytes,
  });

  final String username;
  final int streakDays;
  final int weeklySteps;
  final Uint8List? avatarBytes;
}
