import 'package:flutter/foundation.dart';

import '../../../core/mock/mock_data.dart';

/// Supported cheer reaction emoji for long-press quick reactions.
enum CheerReaction {
  clap('👏', 'Clap'),
  fire('🔥', 'Fire'),
  muscle('💪', 'Strong'),
  heart('❤️', 'Love');

  const CheerReaction(this.emoji, this.label);

  final String emoji;
  final String label;
}

@immutable
class CheerSender {
  const CheerSender({
    required this.name,
    required this.initial,
    required this.accent,
    required this.reaction,
  });

  final String name;
  final String initial;
  final FriendAccent accent;
  final CheerReaction reaction;
}

@immutable
class CheerInboxGroup {
  const CheerInboxGroup({
    required this.id,
    required this.summary,
    required this.senders,
    required this.reactions,
    required this.createdAt,
    this.isUnread = true,
  });

  final String id;
  final String summary;
  final List<CheerSender> senders;
  final List<CheerReaction> reactions;
  final DateTime createdAt;
  final bool isUnread;

  CheerInboxGroup copyWith({
    String? id,
    String? summary,
    List<CheerSender>? senders,
    List<CheerReaction>? reactions,
    DateTime? createdAt,
    bool? isUnread,
  }) {
    return CheerInboxGroup(
      id: id ?? this.id,
      summary: summary ?? this.summary,
      senders: senders ?? this.senders,
      reactions: reactions ?? this.reactions,
      createdAt: createdAt ?? this.createdAt,
      isUnread: isUnread ?? this.isUnread,
    );
  }
}
