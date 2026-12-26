import 'package:flutter/material.dart';

import '../../feed/domain/feed_models.dart';

@immutable
class ProfileBadge {
  const ProfileBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.tier,
    required this.isEarned,
    this.earnedDate,
    this.progressCurrent = 0,
    this.progressTarget = 1,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final BadgeTier tier;
  final bool isEarned;
  final DateTime? earnedDate;
  final int progressCurrent;
  final int progressTarget;

  double get progress => progressTarget <= 0
      ? 0
      : (progressCurrent / progressTarget).clamp(0.0, 1.0);
}
