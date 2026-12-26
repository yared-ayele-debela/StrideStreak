import '../../../core/mock/mock_data.dart';
import '../domain/feed_models.dart';

/// UI-only mock feed data source with deterministic pagination and delays.
class MockFeedRepository {
  const MockFeedRepository({
    this.pageDelay = const Duration(seconds: 1),
    this.refreshDelay = const Duration(milliseconds: 850),
    this.maxPages = 4,
  });

  final Duration pageDelay;
  final Duration refreshDelay;
  final int maxPages;

  /// Synchronously builds the initial 10 posts for [tab].
  List<FeedPost> initialPosts(FeedTab tab) {
    return _buildPage(tab: tab, page: 1, pageSize: 10);
  }

  /// Simulates fetching the next page of 10 posts after [pageDelay] (1 second).
  Future<List<FeedPost>> fetchPage({
    required FeedTab tab,
    required int page,
    int pageSize = 10,
  }) async {
    await Future<void>.delayed(pageDelay);
    if (page > maxPages) return const [];
    return _buildPage(tab: tab, page: page, pageSize: pageSize);
  }

  /// Simulates pull-to-refresh latency and returns a refreshed first page.
  Future<List<FeedPost>> refreshFeed(FeedTab tab) async {
    await Future<void>.delayed(refreshDelay);
    return _buildPage(tab: tab, page: 1, pageSize: 10);
  }

  List<FeedPost> _buildPage({
    required FeedTab tab,
    required int page,
    required int pageSize,
  }) {
    final now = DateTime.now();
    if (page == 1) {
      return tab == FeedTab.following
          ? _followingPageOne(now)
          : _discoverPageOne(now);
    }

    final prefix = tab == FeedTab.following ? 'fol' : 'dis';
    final authors = tab == FeedTab.following
        ? _followingAuthors
        : _discoverAuthors;

    return List<FeedPost>.generate(pageSize, (index) {
      final globalIndex = (page - 1) * pageSize + index;
      final author = authors[globalIndex % authors.length];
      final createdAt = now.subtract(
        Duration(hours: 3 + globalIndex * 2, minutes: (index * 11) % 55),
      );
      final id = '${prefix}_p${page}_$index';
      final variant = index % 4;

      switch (variant) {
        case 0:
          return FeedPost(
            id: id,
            type: PostType.photo,
            authorName: author.name,
            authorHandle: author.handle,
            authorInitial: author.initial,
            authorStreak: author.streak,
            authorAccent: author.accent,
            createdAt: createdAt,
            caption: _photoCaptions[globalIndex % _photoCaptions.length],
            likeCount: 14 + (globalIndex * 3) % 42,
            cheerCount: 4 + globalIndex % 15,
            photoTheme:
                PostPhotoTheme.values[globalIndex % PostPhotoTheme.values.length],
            photoLocationLabel:
                _photoLocations[globalIndex % _photoLocations.length],
            comments: _sampleComments(id, now, globalIndex),
          );
        case 1:
          final milestoneDays = _milestoneDaysList[
              globalIndex % _milestoneDaysList.length];
          return FeedPost(
            id: id,
            type: PostType.milestone,
            authorName: author.name,
            authorHandle: author.handle,
            authorInitial: author.initial,
            authorStreak: milestoneDays,
            authorAccent: author.accent,
            createdAt: createdAt,
            caption:
                'Hit $milestoneDays straight days without missing my goal! Grateful for the crew keeping me moving.',
            likeCount: 38 + (globalIndex * 5) % 60,
            cheerCount: 19 + globalIndex % 25,
            milestoneDays: milestoneDays,
            milestoneHeadline: '$milestoneDays-DAY STREAK!',
            totalSteps: milestoneDays * 8650 + (globalIndex * 430),
            comments: _sampleComments(id, now, globalIndex + 1),
          );
        case 2:
          final distance = 3.8 + (globalIndex % 6) * 0.9;
          final duration = (distance * 11.2).round();
          return FeedPost(
            id: id,
            type: PostType.walk,
            authorName: author.name,
            authorHandle: author.handle,
            authorInitial: author.initial,
            authorStreak: author.streak,
            authorAccent: author.accent,
            createdAt: createdAt,
            caption: _walkCaptions[globalIndex % _walkCaptions.length],
            likeCount: 21 + (globalIndex * 4) % 34,
            cheerCount: 9 + globalIndex % 16,
            walkDistanceKm: double.parse(distance.toStringAsFixed(1)),
            walkDurationMinutes: duration,
            walkSteps: (distance * 1310).round(),
            walkRouteName: _routeNames[globalIndex % _routeNames.length],
            comments: _sampleComments(id, now, globalIndex + 2),
          );
        default:
          final badge = _badges[globalIndex % _badges.length];
          return FeedPost(
            id: id,
            type: PostType.badge,
            authorName: author.name,
            authorHandle: author.handle,
            authorInitial: author.initial,
            authorStreak: author.streak,
            authorAccent: author.accent,
            createdAt: createdAt,
            caption:
                'Just unlocked the ${badge.title} badge! Next stop: Gold League promotion.',
            likeCount: 29 + (globalIndex * 3) % 45,
            cheerCount: 14 + globalIndex % 18,
            badgeTitle: badge.title,
            badgeSubtitle: badge.subtitle,
            badgeTier: badge.tier,
            badgeEmblem: badge.emblem,
            comments: _sampleComments(id, now, globalIndex + 3),
          );
      }
    });
  }

  List<FeedPost> _followingPageOne(DateTime now) {
    return [
      FeedPost(
        id: 'fol_1',
        type: PostType.photo,
        authorName: 'Maya Chen',
        authorHandle: '@maya_walks',
        authorInitial: 'M',
        authorStreak: 24,
        authorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(minutes: 14)),
        caption:
            'Caught the golden light along the river trail before work. 6,200 steps already in the bank!',
        likeCount: 34,
        cheerCount: 12,
        photoTheme: PostPhotoTheme.sunrisePark,
        photoLocationLabel: 'Riverside Park Loop',
        comments: [
          FeedComment(
            id: 'c_fol_1_1',
            authorName: 'Liam Ortiz',
            authorInitial: 'L',
            authorStreak: 19,
            authorAccent: FriendAccent.skyBlue,
            text: 'That morning light is unbeatable. Saving my steps for sunset!',
            createdAt: now.subtract(const Duration(minutes: 9)),
            likeCount: 5,
            replies: [
              FeedComment(
                id: 'c_fol_1_1_r1',
                authorName: 'Maya Chen',
                authorInitial: 'M',
                authorStreak: 24,
                authorAccent: FriendAccent.primary,
                text: 'Do it! The breeze out there today is super refreshing.',
                createdAt: now.subtract(const Duration(minutes: 5)),
                likeCount: 3,
              ),
            ],
          ),
          FeedComment(
            id: 'c_fol_1_2',
            authorName: 'Zoe Patel',
            authorInitial: 'Z',
            authorStreak: 30,
            authorAccent: FriendAccent.streakOrange,
            text: 'Early bird crew undefeated 🔥',
            createdAt: now.subtract(const Duration(minutes: 3)),
            likeCount: 2,
          ),
        ],
      ),
      FeedPost(
        id: 'fol_2',
        type: PostType.milestone,
        authorName: 'Zoe Patel',
        authorHandle: '@zoe_strides',
        authorInitial: 'Z',
        authorStreak: 30,
        authorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(minutes: 42)),
        caption:
            'A full month of hitting my daily goal—rain, travel, and sleepy Mondays included!',
        likeCount: 89,
        cheerCount: 41,
        milestoneDays: 30,
        milestoneHeadline: '30-DAY STREAK!',
        totalSteps: 268450,
        comments: [
          FeedComment(
            id: 'c_fol_2_1',
            authorName: 'Noah Brooks',
            authorInitial: 'N',
            authorStreak: 15,
            authorAccent: FriendAccent.gold,
            text: 'Huge milestone Zoe! 268k steps in 30 days is inspiring.',
            createdAt: now.subtract(const Duration(minutes: 28)),
            likeCount: 8,
          ),
        ],
      ),
      FeedPost(
        id: 'fol_3',
        type: PostType.walk,
        authorName: 'Liam Ortiz',
        authorHandle: '@liam_onfoot',
        authorInitial: 'L',
        authorStreak: 19,
        authorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 20)),
        caption:
            'Lunch break power loop around the botanical gardens. Cleared my head and crushed today\'s mini-challenge.',
        likeCount: 27,
        cheerCount: 10,
        walkDistanceKm: 5.8,
        walkDurationMinutes: 54,
        walkSteps: 7640,
        walkRouteName: 'Botanical Ridge Loop',
        comments: [
          FeedComment(
            id: 'c_fol_3_1',
            authorName: 'Aria Kim',
            authorInitial: 'A',
            authorStreak: 11,
            authorAccent: FriendAccent.skyBlue,
            text: 'Adding this loop to my weekend list!',
            createdAt: now.subtract(const Duration(minutes: 50)),
            likeCount: 4,
          ),
        ],
      ),
      FeedPost(
        id: 'fol_4',
        type: PostType.badge,
        authorName: 'Noah Brooks',
        authorHandle: '@noah_steps',
        authorInitial: 'N',
        authorStreak: 15,
        authorAccent: FriendAccent.gold,
        createdAt: now.subtract(const Duration(hours: 2, minutes: 10)),
        caption:
            'Five straight days walking before 8 AM finally paid off with a shiny new badge!',
        likeCount: 43,
        cheerCount: 18,
        badgeTitle: 'Early Bird Walker',
        badgeSubtitle: 'Logged 3,000+ steps before 8 AM for 5 days straight',
        badgeTier: BadgeTier.gold,
        badgeEmblem: BadgeEmblem.sunrise,
        comments: const [],
      ),
      FeedPost(
        id: 'fol_5',
        type: PostType.photo,
        authorName: 'Aria Kim',
        authorHandle: '@aria_trail',
        authorInitial: 'A',
        authorStreak: 11,
        authorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(hours: 3, minutes: 5)),
        caption:
            'Salty ocean air and podcasts for an hour. Easily the best part of my afternoon.',
        likeCount: 48,
        cheerCount: 15,
        photoTheme: PostPhotoTheme.coastalTrail,
        photoLocationLabel: 'Harbor Boardwalk',
        comments: const [],
      ),
      FeedPost(
        id: 'fol_6',
        type: PostType.walk,
        authorName: 'Maya Chen',
        authorHandle: '@maya_walks',
        authorInitial: 'M',
        authorStreak: 24,
        authorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(hours: 5)),
        caption: 'Evening cooldown walk with the dog. Easy pace, happy legs.',
        likeCount: 19,
        cheerCount: 7,
        walkDistanceKm: 3.4,
        walkDurationMinutes: 36,
        walkSteps: 4480,
        walkRouteName: 'Cedar Creek Path',
        comments: const [],
      ),
      FeedPost(
        id: 'fol_7',
        type: PostType.badge,
        authorName: 'Liam Ortiz',
        authorHandle: '@liam_onfoot',
        authorInitial: 'L',
        authorStreak: 19,
        authorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(hours: 7)),
        caption: 'Crossed 10,000 steps 7 days in a row—Gold League here I come!',
        likeCount: 52,
        cheerCount: 22,
        badgeTitle: '10K Club',
        badgeSubtitle: 'Completed 10,000+ steps every day for a full week',
        badgeTier: BadgeTier.primary,
        badgeEmblem: BadgeEmblem.bolt,
        comments: const [],
      ),
      FeedPost(
        id: 'fol_8',
        type: PostType.photo,
        authorName: 'Noah Brooks',
        authorHandle: '@noah_steps',
        authorInitial: 'N',
        authorStreak: 15,
        authorAccent: FriendAccent.gold,
        createdAt: now.subtract(const Duration(hours: 9)),
        caption: 'Crossed the pedestrian bridge right as the skyline lit up.',
        likeCount: 31,
        cheerCount: 9,
        photoTheme: PostPhotoTheme.cityBridge,
        photoLocationLabel: 'Eastside Skybridge',
        comments: const [],
      ),
      FeedPost(
        id: 'fol_9',
        type: PostType.milestone,
        authorName: 'Aria Kim',
        authorHandle: '@aria_trail',
        authorInitial: 'A',
        authorStreak: 14,
        authorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(hours: 12)),
        caption: 'Two weeks locked in and earned a bonus Streak Freeze!',
        likeCount: 64,
        cheerCount: 28,
        milestoneDays: 14,
        milestoneHeadline: '14-DAY STREAK!',
        totalSteps: 119200,
        comments: const [],
      ),
      FeedPost(
        id: 'fol_10',
        type: PostType.walk,
        authorName: 'Zoe Patel',
        authorHandle: '@zoe_strides',
        authorInitial: 'Z',
        authorStreak: 30,
        authorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(hours: 16)),
        caption: 'Brisk hilltop climb to kick off the weekend right.',
        likeCount: 41,
        cheerCount: 16,
        walkDistanceKm: 7.2,
        walkDurationMinutes: 68,
        walkSteps: 9540,
        walkRouteName: 'Lookout Summit Trail',
        comments: const [],
      ),
    ];
  }

  List<FeedPost> _discoverPageOne(DateTime now) {
    return [
      FeedPost(
        id: 'dis_1',
        type: PostType.milestone,
        authorName: 'Elena Rossi',
        authorHandle: '@elena_treks',
        authorInitial: 'E',
        authorStreak: 30,
        authorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(minutes: 18)),
        caption:
            '30 days of outdoor walks! Started with 5k a day and now 10k feels effortless.',
        likeCount: 124,
        cheerCount: 53,
        milestoneDays: 30,
        milestoneHeadline: '30-DAY STREAK!',
        totalSteps: 312480,
        comments: [
          FeedComment(
            id: 'c_dis_1_1',
            authorName: 'Devon Park',
            authorInitial: 'D',
            authorStreak: 42,
            authorAccent: FriendAccent.primary,
            text: 'Welcome to the 30-day club! Keep the flame burning!',
            createdAt: now.subtract(const Duration(minutes: 8)),
            likeCount: 11,
          ),
        ],
      ),
      FeedPost(
        id: 'dis_2',
        type: PostType.walk,
        authorName: 'Devon Park',
        authorHandle: '@devon_miles',
        authorInitial: 'D',
        authorStreak: 42,
        authorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(minutes: 55)),
        caption:
            'Found a shaded pine loop near the reservoir. Super quiet and zero traffic lights.',
        likeCount: 62,
        cheerCount: 21,
        walkDistanceKm: 8.1,
        walkDurationMinutes: 76,
        walkSteps: 10820,
        walkRouteName: 'Pine Reservoir Circuit',
        comments: const [],
      ),
      FeedPost(
        id: 'dis_3',
        type: PostType.photo,
        authorName: 'Sora Takahashi',
        authorHandle: '@sora_steps',
        authorInitial: 'S',
        authorStreak: 27,
        authorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(hours: 1, minutes: 40)),
        caption:
            'Misty pine canopy after an early shower. Smelled like cedar the entire 5km.',
        likeCount: 77,
        cheerCount: 25,
        photoTheme: PostPhotoTheme.forestPath,
        photoLocationLabel: 'Emerald Forest Trail',
        comments: const [],
      ),
      FeedPost(
        id: 'dis_4',
        type: PostType.badge,
        authorName: 'Marcus Bell',
        authorHandle: '@marcus_pace',
        authorInitial: 'M',
        authorStreak: 36,
        authorAccent: FriendAccent.gold,
        createdAt: now.subtract(const Duration(hours: 2, minutes: 35)),
        caption:
            'Top 3 finish in Diamond League this week! Shoutout to everyone pushing the pace.',
        likeCount: 95,
        cheerCount: 39,
        badgeTitle: 'Diamond Podium',
        badgeSubtitle: 'Finished Top 3 in the weekly Diamond League',
        badgeTier: BadgeTier.skyBlue,
        badgeEmblem: BadgeEmblem.trophy,
        comments: const [],
      ),
      FeedPost(
        id: 'dis_5',
        type: PostType.photo,
        authorName: 'Priya Nair',
        authorHandle: '@priya_roams',
        authorInitial: 'P',
        authorStreak: 21,
        authorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(hours: 4)),
        caption:
            'Chased the sunset along the ridge overlook to wrap up 9,400 steps.',
        likeCount: 58,
        cheerCount: 19,
        photoTheme: PostPhotoTheme.goldenHour,
        photoLocationLabel: 'Sunset Overlook',
        comments: const [],
      ),
      FeedPost(
        id: 'dis_6',
        type: PostType.walk,
        authorName: 'Elena Rossi',
        authorHandle: '@elena_treks',
        authorInitial: 'E',
        authorStreak: 30,
        authorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(hours: 6)),
        caption: 'Coffee-to-coffee neighborhood loop with friends.',
        likeCount: 33,
        cheerCount: 11,
        walkDistanceKm: 4.6,
        walkDurationMinutes: 45,
        walkSteps: 6120,
        walkRouteName: 'Old Town Promenade',
        comments: const [],
      ),
      FeedPost(
        id: 'dis_7',
        type: PostType.badge,
        authorName: 'Sora Takahashi',
        authorHandle: '@sora_steps',
        authorInitial: 'S',
        authorStreak: 27,
        authorAccent: FriendAccent.skyBlue,
        createdAt: now.subtract(const Duration(hours: 8)),
        caption: 'Climbed 400m of elevation across three trails this week!',
        likeCount: 49,
        cheerCount: 17,
        badgeTitle: 'Hill Climber',
        badgeSubtitle: 'Logged 400m+ elevation gain in a single week',
        badgeTier: BadgeTier.streakOrange,
        badgeEmblem: BadgeEmblem.mountain,
        comments: const [],
      ),
      FeedPost(
        id: 'dis_8',
        type: PostType.photo,
        authorName: 'Devon Park',
        authorHandle: '@devon_miles',
        authorInitial: 'D',
        authorStreak: 42,
        authorAccent: FriendAccent.primary,
        createdAt: now.subtract(const Duration(hours: 10)),
        caption: 'Crisp mountain ridge morning—worth setting the 6 AM alarm.',
        likeCount: 84,
        cheerCount: 29,
        photoTheme: PostPhotoTheme.mountainRidge,
        photoLocationLabel: 'Bluebell Ridge',
        comments: const [],
      ),
      FeedPost(
        id: 'dis_9',
        type: PostType.milestone,
        authorName: 'Marcus Bell',
        authorHandle: '@marcus_pace',
        authorInitial: 'M',
        authorStreak: 60,
        authorAccent: FriendAccent.gold,
        createdAt: now.subtract(const Duration(hours: 14)),
        caption: 'Two months unbroken! Small daily walks really stack up.',
        likeCount: 152,
        cheerCount: 68,
        milestoneDays: 60,
        milestoneHeadline: '60-DAY STREAK!',
        totalSteps: 594300,
        comments: const [],
      ),
      FeedPost(
        id: 'dis_10',
        type: PostType.walk,
        authorName: 'Priya Nair',
        authorHandle: '@priya_roams',
        authorInitial: 'P',
        authorStreak: 21,
        authorAccent: FriendAccent.streakOrange,
        createdAt: now.subtract(const Duration(hours: 18)),
        caption: 'Midday reset walk along the canal towpath.',
        likeCount: 37,
        cheerCount: 14,
        walkDistanceKm: 5.2,
        walkDurationMinutes: 49,
        walkSteps: 6890,
        walkRouteName: 'Grand Canal Towpath',
        comments: const [],
      ),
    ];
  }

  List<FeedComment> _sampleComments(String postId, DateTime now, int seed) {
    if (seed.isOdd) return const [];
    return [
      FeedComment(
        id: 'c_${postId}_0',
        authorName: 'Maya Chen',
        authorInitial: 'M',
        authorStreak: 24,
        authorAccent: FriendAccent.primary,
        text: 'Awesome work keeping the momentum going!',
        createdAt: now.subtract(Duration(minutes: 25 + seed)),
        likeCount: 3 + seed % 5,
      ),
    ];
  }
}

class _MockAuthor {
  const _MockAuthor({
    required this.name,
    required this.handle,
    required this.initial,
    required this.streak,
    required this.accent,
  });

  final String name;
  final String handle;
  final String initial;
  final int streak;
  final FriendAccent accent;
}

class _MockBadgeSpec {
  const _MockBadgeSpec({
    required this.title,
    required this.subtitle,
    required this.tier,
    required this.emblem,
  });

  final String title;
  final String subtitle;
  final BadgeTier tier;
  final BadgeEmblem emblem;
}

const List<_MockAuthor> _followingAuthors = [
  _MockAuthor(
    name: 'Maya Chen',
    handle: '@maya_walks',
    initial: 'M',
    streak: 24,
    accent: FriendAccent.primary,
  ),
  _MockAuthor(
    name: 'Liam Ortiz',
    handle: '@liam_onfoot',
    initial: 'L',
    streak: 19,
    accent: FriendAccent.skyBlue,
  ),
  _MockAuthor(
    name: 'Zoe Patel',
    handle: '@zoe_strides',
    initial: 'Z',
    streak: 30,
    accent: FriendAccent.streakOrange,
  ),
  _MockAuthor(
    name: 'Noah Brooks',
    handle: '@noah_steps',
    initial: 'N',
    streak: 15,
    accent: FriendAccent.gold,
  ),
  _MockAuthor(
    name: 'Aria Kim',
    handle: '@aria_trail',
    initial: 'A',
    streak: 11,
    accent: FriendAccent.skyBlue,
  ),
];

const List<_MockAuthor> _discoverAuthors = [
  _MockAuthor(
    name: 'Elena Rossi',
    handle: '@elena_treks',
    initial: 'E',
    streak: 30,
    accent: FriendAccent.streakOrange,
  ),
  _MockAuthor(
    name: 'Devon Park',
    handle: '@devon_miles',
    initial: 'D',
    streak: 42,
    accent: FriendAccent.primary,
  ),
  _MockAuthor(
    name: 'Sora Takahashi',
    handle: '@sora_steps',
    initial: 'S',
    streak: 27,
    accent: FriendAccent.skyBlue,
  ),
  _MockAuthor(
    name: 'Marcus Bell',
    handle: '@marcus_pace',
    initial: 'M',
    streak: 36,
    accent: FriendAccent.gold,
  ),
  _MockAuthor(
    name: 'Priya Nair',
    handle: '@priya_roams',
    initial: 'P',
    streak: 21,
    accent: FriendAccent.streakOrange,
  ),
];

const List<int> _milestoneDaysList = [30, 14, 21, 50, 7, 100];

const List<String> _photoCaptions = [
  'Quick coffee walk turned into 5,000 steps before 9 AM.',
  'Fresh air and a brand-new playlist made today fly by.',
  'Blue skies and shady trees—zero excuses to stay indoors!',
  'Wrapped up my daily goal with an evening stroll around the lake.',
  'Best way to reset after a long day at the desk.',
];

const List<String> _photoLocations = [
  'Meadow Park Trail',
  'Harbor Promenade',
  'Northside Greenway',
  'Lakeside Loop',
  'Hilltop Gardens',
];

const List<String> _walkCaptions = [
  'Steady tempo walk with zero stops—felt great from kilometer one.',
  'Explored a new side path today and stumbled on an awesome overlook.',
  'Got all my remaining steps done in one brisk afternoon loop!',
  'Weekend long walk checked off. Time for smoothies.',
];

const List<String> _routeNames = [
  'Willow Creek Loop',
  'Waterfront Greenway',
  'Oak Ridge Circuit',
  'Midtown Park Connector',
  'Sunrise Bluff Trail',
];

const List<_MockBadgeSpec> _badges = [
  _MockBadgeSpec(
    title: 'Weekend Warrior',
    subtitle: 'Completed 16,000+ combined steps on Saturday & Sunday',
    tier: BadgeTier.gold,
    emblem: BadgeEmblem.trophy,
  ),
  _MockBadgeSpec(
    title: 'Streak Guardian',
    subtitle: 'Maintained a 14-day streak without using a freeze',
    tier: BadgeTier.skyBlue,
    emblem: BadgeEmblem.shield,
  ),
  _MockBadgeSpec(
    title: 'Dawn Strider',
    subtitle: 'Started 5 walks before sunrise this month',
    tier: BadgeTier.streakOrange,
    emblem: BadgeEmblem.sunrise,
  ),
  _MockBadgeSpec(
    title: '10K Finisher',
    subtitle: 'Hit 10,000 steps in a single outing',
    tier: BadgeTier.primary,
    emblem: BadgeEmblem.bolt,
  ),
];
