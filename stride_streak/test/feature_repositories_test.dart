import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stride_streak/core/config/app_config.dart';
import 'package:stride_streak/core/db/user_database.dart';
import 'package:stride_streak/core/network/api_client.dart';
import 'package:stride_streak/core/network/auth_event_bus.dart';
import 'package:stride_streak/core/network/friendly_error_mapper.dart';
import 'package:stride_streak/core/storage/token_store.dart';
import 'package:stride_streak/features/challenges/data/challenges_repository.dart';
import 'package:stride_streak/features/cheers/data/cheers_notifications_repository.dart';
import 'package:stride_streak/features/feed/data/feed_repository.dart';
import 'package:stride_streak/features/home/data/home_streak_repository.dart';
import 'package:stride_streak/features/leaderboard/data/leaderboard_repository.dart';
import 'package:stride_streak/features/profile/data/profile_badges_repository.dart';
import 'package:stride_streak/features/search/data/social_graph_repository.dart';
import 'package:stride_streak/features/settings/data/settings_repository.dart';
import 'package:stride_streak/features/walks/data/walks_repository.dart';

class _RouterMockAdapter implements HttpClientAdapter {
  _RouterMockAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => _handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: const <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      TokenStore.hasLaunchedBeforeKey: true,
    });
  });

  ApiClient buildClient(
    Future<ResponseBody> Function(RequestOptions options) handler,
  ) {
    final tokenStore = TokenStore(storage: InMemorySecureStorage());
    final bus = AuthEventBus();
    addTearDown(bus.dispose);
    return ApiClient(
      config: AppConfig.forEnvironment(AppEnvironment.dev),
      tokenStore: tokenStore,
      authEventBus: bus,
      httpClientAdapter: _RouterMockAdapter(handler),
      forceEnableLogging: false,
      retryDelayFn: (_) async {},
    );
  }

  test(
    '1. HomeStreakRepository caches GET /home and suppresses celebration when held',
    () async {
      final db = UserDatabase.inMemory(userId: 1);
      addTearDown(db.close);

      final api = buildClient((options) async {
        if (options.path == '/home') {
          return _json({
            'data': {
              'today': {
                'date': '2026-12-22',
                'steps': 9500,
                'goal': 8000,
                'remaining_steps': 0,
                'validation_status': 'held',
              },
              'streak': {'current': 14, 'longest': 20},
              'freezes_available': 2,
              'streak_at_risk': false,
            },
          });
        }
        return _json({
          'data': {
            'current': 14,
            'longest': 20,
            'total_steps': 120000,
            'freezes_available': 2,
            'month': '2026-12',
            'history': [
              {'date': '2026-12-22', 'status': 'met', 'is_provisional': true},
            ],
          },
        });
      });

      final repo = RemoteHomeStreakRepository(api: api, db: db);
      final homeRes = await repo.fetchHome();
      expect(homeRes.isSuccess, isTrue);
      expect(homeRes.dataOrNull!.steps, 9500);
      // Held steps must NOT trigger celebration!
      expect(homeRes.dataOrNull!.isCleanGoalReached, isFalse);

      final cached = await repo.readCachedHome();
      expect(cached?.currentStreak, 14);

      final streakRes = await repo.fetchStreak('2026-12');
      expect(streakRes.dataOrNull!.history.single.status, 'met');
    },
  );

  test(
    '2 & 3. SocialGraphRepository & ProfileBadgesRepository handle search, follow, private 403, and unseen badges',
    () async {
      final api = buildClient((options) async {
        switch (options.path) {
          case '/users/search':
            return _json({
              'data': [
                {'id': 5, 'name': 'Maya', 'username': 'maya_walks'},
              ],
              'meta': {'next_cursor': 'c2', 'has_more': true},
            });
          case '/users/9/profile':
            return _json({
              'message': 'Private account',
              'code': 'FORBIDDEN',
            }, status: 403);
          case '/badges/unseen':
            return _json({
              'data': [
                {
                  'id': 7,
                  'slug': 'streak_7',
                  'name': '7-Day Flame',
                  'description': '7 days',
                },
              ],
            });
          default:
            return _json({
              'data': {'status': 'pending'},
            });
        }
      });

      final social = RemoteSocialGraphRepository(api);
      final search = await social.searchUsers('maya');
      expect(search.dataOrNull!.items.single.username, 'maya_walks');
      expect(search.dataOrNull!.hasMore, isTrue);

      final profiles = RemoteProfileBadgesRepository(api);
      final locked = await profiles.getPublicProfile(9);
      expect(locked.dataOrNull!.access, PublicProfileAccess.privateLocked);

      final unseen = await profiles.getUnseenBadges();
      expect(unseen.dataOrNull!.single.slug, 'streak_7');
    },
  );

  test(
    '4. ApiFeedPaginatedNotifier deduplicates cursor pages and rolls back optimistic like on 429',
    () async {
      var pageCalls = 0;
      final api = buildClient((options) async {
        if (options.path == '/feed') {
          pageCalls++;
          if (pageCalls == 1) {
            return _json({
              'data': [
                {
                  'id': 1,
                  'type': 'photo',
                  'user': {'id': 1, 'name': 'A'},
                  'likes_count': 4,
                  'is_liked': false,
                },
                {
                  'id': 2,
                  'type': 'photo',
                  'user': {'id': 2, 'name': 'B'},
                  'likes_count': 1,
                  'is_liked': false,
                },
              ],
              'meta': {'next_cursor': 'next_1', 'has_more': true},
            });
          }
          return _json({
            'data': [
              // Duplicate id=2 should be deduplicated cleanly.
              {
                'id': 2,
                'type': 'photo',
                'user': {'id': 2, 'name': 'B'},
                'likes_count': 1,
                'is_liked': false,
              },
              {
                'id': 3,
                'type': 'walk',
                'user': {'id': 3, 'name': 'C'},
                'likes_count': 8,
                'is_liked': true,
              },
            ],
            'meta': {'next_cursor': null, 'has_more': false},
          });
        }
        if (options.path == '/posts/1/like') {
          return _json({
            'message': 'Too many requests',
            'code': 'RATE_LIMITED',
          }, status: 429);
        }
        return _json({});
      });

      final container = ProviderContainer(
        overrides: [
          feedApiRepositoryProvider.overrideWithValue(
            RemoteFeedApiRepository(api),
          ),
        ],
      );
      addTearDown(container.dispose);

      final sub = container.listen(
        apiFeedPaginatedProvider('following'),
        (_, _) {},
      );
      addTearDown(sub.close);

      final initial = await container.read(
        apiFeedPaginatedProvider('following').future,
      );
      expect(initial.items.map((e) => e.id), [1, 2]);

      await container
          .read(apiFeedPaginatedProvider('following').notifier)
          .loadMore();
      final afterLoadMore = container
          .read(apiFeedPaginatedProvider('following'))
          .value!;
      expect(afterLoadMore.items.map((e) => e.id), [1, 2, 3]);
      expect(afterLoadMore.hasMore, isFalse);

      String? toastMessage;
      final ok = await container
          .read(apiFeedPaginatedProvider('following').notifier)
          .toggleLike(1, onError: (m) => toastMessage = m);

      expect(ok, isFalse);
      expect(toastMessage, 'Slow down a little');
      // Rolled back cleanly to original state.
      final post1 = container
          .read(apiFeedPaginatedProvider('following'))
          .value!
          .items
          .first;
      expect(post1.isLiked, isFalse);
      expect(post1.likesCount, 4);
    },
  );

  test(
    '5, 6, 7. Leaderboard countdown + realtime reorder, Challenges share link, and Cheer 409 mapping',
    () async {
      final api = buildClient((options) async {
        switch (options.path) {
          case '/league/current':
            return _json({
              'data': {
                'id': 11,
                'tier': {'name': 'Gold', 'rank': 3},
                'time_left_seconds': 3600,
                'members': [
                  {
                    'id': 1,
                    'user_id': 10,
                    'name': 'Alex',
                    'rank': 1,
                    'weekly_steps': 50000,
                  },
                  {
                    'id': 2,
                    'user_id': 20,
                    'name': 'Sam',
                    'rank': 2,
                    'weekly_steps': 45000,
                  },
                ],
              },
            });
          case '/challenges/5/share':
            return _json({
              'data': {
                'code': 'WALK55',
                'web_url': 'https://stridestreak.app/c/WALK55',
                'deep_link': 'stridestreak://challenge/5',
              },
            });
          case '/users/20/cheers':
            return _json({
              'message': 'Already cheered today',
              'code': 'ALREADY_CHEERED',
            }, status: 409);
          default:
            return _json({});
        }
      });

      final container = ProviderContainer(
        overrides: [
          leaderboardRepositoryProvider.overrideWithValue(
            RemoteLeaderboardRepository(api),
          ),
        ],
      );
      addTearDown(container.dispose);

      final leagueSub = container.listen(currentLeagueProvider, (_, _) {});
      addTearDown(leagueSub.close);

      final league = await container.read(currentLeagueProvider.future);
      expect(league.tierName, 'Gold');
      expect(league.timeLeftSeconds, 3600);

      // Realtime rank update pushes Sam ahead of Alex in place.
      container
          .read(currentLeagueProvider.notifier)
          .applyRealtimeRankUpdate(userId: 20, weeklySteps: 62000);
      final updated = container.read(currentLeagueProvider).value!;
      expect(updated.members.first.userId, 20);
      expect(updated.members.first.rank, 1);

      final challenges = RemoteChallengesRepository(api);
      final share = await challenges.getShareLink(5);
      expect(share.dataOrNull!.code, 'WALK55');

      final cheers = RemoteCheersNotificationsRepository(api);
      final cheerRes = await cheers.sendCheer(20);
      expect(cheerRes.isFailure, isTrue);
      expect(
        FriendlyErrorMapper.messageFor(
          cheerRes.errorOrNull!,
          contextHint: 'cheer',
        ),
        'Already sent today',
      );
    },
  );

  test(
    '8 & 9. WalksRepository queues failed walk in Drift and flushes on recovery; SettingsRepository parses legal versions',
    () async {
      final db = UserDatabase.inMemory(userId: 1);
      addTearDown(db.close);

      var failWalk = true;
      final api = buildClient((options) async {
        if (options.path == '/walks' && options.method == 'POST') {
          if (failWalk) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          }
          return _json({
            'data': {
              'id': 99,
              'distance_m': 2400,
              'duration_s': 1500,
              'started_at': '2026-12-22T09:00:00Z',
              'ended_at': '2026-12-22T09:25:00Z',
            },
          }, status: 201);
        }
        if (options.path == '/legal/versions') {
          return _json({
            'data': {
              'terms_version': '2.1',
              'privacy_version': '2.0',
              'min_supported_version': '1.0.0',
            },
          });
        }
        return _json({});
      });

      final walks = RemoteWalksRepository(api: api, db: db);
      final firstTry = await walks.uploadOrQueueWalk(
        localId: 'walk_local_1',
        payload: {'distance_m': 2400, 'duration_s': 1500},
      );
      expect(firstTry.isFailure, isTrue);
      expect(await db.pendingWalksDao.getAll(), hasLength(1));

      // Recover network -> flushPendingWalks uploads and removes from Drift.
      failWalk = false;
      final uploaded = await walks.flushPendingWalks(
        nowUtc: DateTime.now().toUtc().add(const Duration(minutes: 1)),
      );
      expect(uploaded, 1);
      expect(await db.pendingWalksDao.getAll(), isEmpty);

      final settings = RemoteSettingsRepository(api);
      final legal = await settings.getLegalVersions();
      expect(legal.dataOrNull!.termsVersion, '2.1');
      expect(legal.dataOrNull!.minSupportedVersion, '1.0.0');
    },
  );

  test(
    'Contract: challenge, email, and walk repositories use Laravel payload keys',
    () async {
      final api = buildClient((options) async {
        if (options.path == '/challenges' && options.method == 'POST') {
          final data = options.data as Map<String, dynamic>;
          expect(data['name'], 'Weekend Sprint');
          expect(data['friend_ids'], [10, 20]);
          expect(data.containsKey('title'), isFalse);
          expect(data.containsKey('invitee_ids'), isFalse);
          return _json({
            'data': {
              'id': 77,
              'name': 'Weekend Sprint',
              'status': 'active',
              'duration_days': 3,
              'start_date': '2026-12-26',
              'end_date': '2026-12-29',
              'share_code': 'SPRINT77',
            },
          }, status: 201);
        }
        if (options.path == '/challenges/77/invite') {
          final data = options.data as Map<String, dynamic>;
          expect(data['friend_ids'], [30]);
          expect(data.containsKey('user_ids'), isFalse);
          return _json({
            'data': {'id': 77, 'name': 'Weekend Sprint'},
          });
        }
        if (options.path == '/me/change-email') {
          final data = options.data as Map<String, dynamic>;
          expect(data['email'], 'runner@example.com');
          expect(data['current_password'], 'secret');
          expect(data.containsKey('new_email'), isFalse);
          expect(data.containsKey('password'), isFalse);
          return _json({'message': 'Confirmation link sent.'});
        }
        if (options.path == '/walks' && options.method == 'POST') {
          return _json({
            'data': {
              'id': 88,
              'distance_m': 3000,
              'duration_s': 1800,
              'started_at': '2026-12-26T10:00:00Z',
              'ended_at': '2026-12-26T10:30:00Z',
            },
          }, status: 201);
        }
        return _json({});
      });

      final challenges = RemoteChallengesRepository(api);
      final created = await challenges.createChallenge(
        title: 'Weekend Sprint',
        durationDays: 3,
        inviteeIds: [10, 20],
      );
      expect(created.isSuccess, isTrue);
      expect(created.dataOrNull!.title, 'Weekend Sprint');
      expect(created.dataOrNull!.inviteCode, 'SPRINT77');
      expect(created.dataOrNull!.startsAt, isNotNull);
      expect(created.dataOrNull!.startsAt?.toUtc().year, 2026);
      expect(created.dataOrNull!.startsAt?.toUtc().month, 12);

      final invited = await challenges.inviteUsers(77, [30]);
      expect(invited.isSuccess, isTrue);

      final settings = RemoteSettingsRepository(api);
      final email = await settings.requestEmailChange(
        newEmail: 'Runner@Example.com',
        password: 'secret',
      );
      expect(email.isSuccess, isTrue);

      final db = UserDatabase.inMemory(userId: 1);
      addTearDown(db.close);
      final walks = RemoteWalksRepository(api: api, db: db);
      final walk = await walks.uploadOrQueueWalk(
        localId: 'walk_contract_1',
        payload: {
          'started_at': '2026-12-26T10:00:00Z',
          'ended_at': '2026-12-26T10:30:00Z',
          'distance_m': 3000,
          'duration_s': 1800,
          'route': [
            {'lat': 37.7, 'lng': -122.4, 't': 0, 'acc': 8},
          ],
        },
      );
      expect(walk.isSuccess, isTrue);
      expect(walk.dataOrNull!.durationSeconds, 1800);
    },
  );

  test(
    'Regression: parses real Laravel JsonResource formats across all fixed endpoints',
    () async {
      final api = buildClient((options) async {
        switch (options.path) {
          case '/feed':
            return _json({
              'data': [
                {
                  'id': 50,
                  'type': 'manual',
                  'caption': 'Morning loop',
                  'visibility': 'public',
                  'likes_count': 7,
                  'comments_count': 3,
                  'liked_by_me': true,
                  'author': {
                    'id': 9,
                    'name': 'Maya Miles',
                    'username': 'maya_miles',
                    'avatar_url': 'https://cdn.example.com/a.jpg',
                    'streak': {'current': 15, 'longest': 22},
                  },
                  'created_at': '2026-12-26T08:00:00Z',
                },
              ],
              'meta': {'next_cursor': null, 'has_more': false},
            });
          case '/posts/50/comments':
            return _json({
              'data': [
                {
                  'id': 88,
                  'post_id': 50,
                  'parent_id': null,
                  'body': 'Nice walk!',
                  'likes_count': 2,
                  'liked_by_me': false,
                  'replies_count': 1,
                  'author': {
                    'id': 12,
                    'name': 'Leo',
                    'username': 'leo_w',
                    'streak': {'current': 6, 'longest': 10},
                  },
                  'replies': [
                    {
                      'id': 89,
                      'post_id': 50,
                      'parent_id': 88,
                      'body': 'Thanks!',
                      'likes_count': 1,
                      'liked_by_me': true,
                      'author': {'id': 9, 'name': 'Maya Miles'},
                    },
                  ],
                },
              ],
              'meta': {'next_cursor': null, 'has_more': false},
            });
          case '/badges':
            return _json({
              'data': [
                {
                  'id': 1,
                  'key': 'first_10k_day',
                  'name': '10K Day',
                  'description': 'Walk 10,000 steps in a day',
                  'icon': 'bolt',
                  'tier': 'silver',
                  'threshold': 10000,
                  'earned': false,
                  'progress': {
                    'current': 6500,
                    'threshold': 10000,
                    'percent': 65.0,
                  },
                },
              ],
            });
          case '/users/42/profile':
            return _json({
              'data': {
                'id': 42,
                'name': 'Private Walker',
                'username': 'private_w',
                'is_private': true,
                'locked': true,
                'follow_status': 'none',
                'followers_count': 10,
                'following_count': 5,
              },
            });
          case '/users/42/report':
            final body = options.data as Map<String, dynamic>;
            expect(body['reason'], 'spam');
            expect(body['note'], 'Fake steps');
            expect(body.containsKey('details'), isFalse);
            return _json({'data': {'id': 1}}, status: 201);
          case '/leaderboard/friends':
          case '/leaderboard/global':
            return _json({
              'data': {
                'period': 'week',
                'my_rank': 1,
                'entries': [
                  {
                    'rank': 1,
                    'steps': 32000,
                    'is_me': true,
                    'user': {
                      'id': 9,
                      'name': 'Maya Miles',
                      'username': 'maya_miles',
                      'streak': {'current': 15, 'longest': 22},
                    },
                  },
                ],
              },
            });
          case '/league/current':
            return _json({
              'data': {
                'league_id': 77,
                'tier': {'id': 3, 'key': 'gold', 'name': 'Gold', 'rank_order': 3},
                'time_left_seconds': 7200,
                'promotion_zone_size': 3,
                'demotion_zone_size': 4,
                'my_rank': 2,
                'members': [
                  {
                    'rank': 2,
                    'rank_change': 1,
                    'weekly_steps': 25000,
                    'zone': 'promotion',
                    'is_me': true,
                    'user': {'id': 9, 'name': 'Maya Miles'},
                  },
                ],
              },
            });
          case '/league/result/latest':
            return _json({
              'data': {
                'id': 301,
                'final_rank': 2,
                'weekly_steps': 48000,
                'result': 'promoted',
                'tier': {'name': 'Silver'},
                'new_tier': {'name': 'Gold'},
              },
            });
          case '/cheers/received':
            return _json({
              'data': [
                {
                  'date': '2026-12-26',
                  'target_key': 'profile',
                  'streak_days': 15,
                  'count': 1,
                  'unread_count': 1,
                  'latest_at': '2026-12-26T09:00:00Z',
                  'cheers': [
                    {
                      'id': 11,
                      'type': 'fire',
                      'read': false,
                      'from_user': {'id': 12, 'name': 'Leo', 'username': 'leo_w'},
                      'created_at': '2026-12-26T09:00:00Z',
                    },
                  ],
                },
              ],
              'meta': {'next_cursor': null, 'has_more': false},
            });
          case '/challenges/5':
            return _json({
              'data': {
                'id': 5,
                'name': 'City Duel',
                'type': 'duel',
                'status': 'completed',
                'duration_days': 3,
                'winner_id': 9,
                'share_code': 'DUEL5',
                'participants': [
                  {
                    'user_id': 9,
                    'status': 'accepted',
                    'rank': 1,
                    'total_steps': 28000,
                    'is_me': true,
                    'user': {'id': 9, 'name': 'Maya Miles'},
                  },
                  {
                    'user_id': 12,
                    'status': 'invited',
                    'rank': null,
                    'total_steps': 0,
                    'is_me': false,
                    'user': {'id': 12, 'name': 'Leo'},
                  },
                ],
                'days_breakdown': [
                  {
                    'date': '2026-12-26',
                    'participants': [
                      {'user_id': 9, 'steps': 9500},
                    ],
                  },
                ],
              },
            });
          case '/challenges/5/share':
            return _json({
              'data': {
                'challenge_id': 5,
                'code': 'DUEL5',
                'share_url': 'https://stridestreak.app/c/DUEL5',
                'deep_link': 'stridestreak://challenge/5',
              },
            });
          case '/walks':
            return _json({
              'data': [
                {
                  'id': 200,
                  'started_at': '2026-12-26T08:00:00Z',
                  'ended_at': '2026-12-26T08:25:00Z',
                  'distance_m': 2100,
                  'duration_s': 1500,
                  'steps': 2700,
                  'calories': 120,
                  'preview_polyline': '_p~iF~ps|U_ulLnnqC_mqNvxq`@',
                  'is_valid': true,
                },
              ],
              'meta': {'next_cursor': null, 'has_more': false},
            });
          case '/me/sessions':
            return _json({
              'data': [
                {
                  'id': 4,
                  'device_name': 'Pixel 9 Pro',
                  'is_current': true,
                  'expires_at': '2027-01-25T00:00:00Z',
                },
              ],
            });
          default:
            return _json({});
        }
      });

      final feed = await RemoteFeedApiRepository(api).getFeed();
      expect(feed.dataOrNull!.items.single.authorName, 'Maya Miles');
      expect(feed.dataOrNull!.items.single.authorStreak, 15);
      expect(feed.dataOrNull!.items.single.commentsCount, 3);

      final comments = await RemoteFeedApiRepository(api).getComments(50);
      expect(comments.dataOrNull!.items.single.authorName, 'Leo');
      expect(comments.dataOrNull!.items.single.replies.single.authorName, 'Maya Miles');

      final badges = await RemoteProfileBadgesRepository(api).getBadges();
      expect(badges.dataOrNull!.single.slug, 'first_10k_day');
      expect(badges.dataOrNull!.single.progress, 6500);
      expect(badges.dataOrNull!.single.target, 10000);
      expect(badges.dataOrNull!.single.isEarned, isFalse);

      final lockedProfile = await RemoteProfileBadgesRepository(api).getPublicProfile(42);
      expect(lockedProfile.dataOrNull!.isLocked, isTrue);
      expect(lockedProfile.dataOrNull!.access, PublicProfileAccess.privateLocked);

      final reportRes = await RemoteSocialGraphRepository(api).reportUser(
        42,
        reason: 'spam',
        details: 'Fake steps',
      );
      expect(reportRes.isSuccess, isTrue);

      final friendsLb = await RemoteLeaderboardRepository(api).getFriendsLeaderboard();
      expect(friendsLb.dataOrNull!.single.name, 'Maya Miles');
      expect(friendsLb.dataOrNull!.single.streak, 15);

      final globalLb = await RemoteLeaderboardRepository(api).getGlobalLeaderboard();
      expect(globalLb.dataOrNull!.single.isCurrentUser, isTrue);

      final league = await RemoteLeaderboardRepository(api).getCurrentLeague();
      expect(league.dataOrNull!.tierRank, 3);
      expect(league.dataOrNull!.promotionZoneCount, 3);
      expect(league.dataOrNull!.demotionZoneCount, 4);
      expect(league.dataOrNull!.members.single.rankChange, 1);

      final result = await RemoteLeaderboardRepository(api).getLatestUnseenResult();
      expect(result.dataOrNull!.outcome, 'promoted');
      expect(result.dataOrNull!.fromTier, 'Silver');
      expect(result.dataOrNull!.toTier, 'Gold');

      final cheerGroups = await RemoteCheersNotificationsRepository(api).getReceivedCheerGroups();
      expect(cheerGroups.dataOrNull!.items.single.cheers.single.senderName, 'Leo');

      final challenge = await RemoteChallengesRepository(api).getChallenge(5);
      expect(challenge.dataOrNull!.winnerUserId, 9);
      expect(challenge.dataOrNull!.participants[1].rank, 0);
      expect(challenge.dataOrNull!.daysBreakdown.single.stepsByUserId[9], 9500);

      final share = await RemoteChallengesRepository(api).getShareLink(5);
      expect(share.dataOrNull!.webUrl, 'https://stridestreak.app/c/DUEL5');

      final db = UserDatabase.inMemory(userId: 1);
      addTearDown(db.close);
      final walks = await RemoteWalksRepository(api: api, db: db).getWalks();
      expect(walks.dataOrNull!.items.single.routePoints, hasLength(3));

      final sessions = await RemoteSettingsRepository(api).getSessions();
      expect(sessions.dataOrNull!.single.name, 'Pixel 9 Pro');
      expect(sessions.dataOrNull!.single.expiresAt, isNotNull);
    },
  );
}
