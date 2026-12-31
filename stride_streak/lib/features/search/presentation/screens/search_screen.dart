import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../feed/presentation/widgets/avatar_flame_badge.dart';
import '../../domain/search_models.dart';
import '../providers/social_graph_controller.dart';
import '../widgets/follow_morph_button.dart';

/// People search screen with 300 ms debounce, removable recent search chips,
/// suggested people, Hero avatar transitions, and animated Follow/Following morph.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _debouncedQuery = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final q = value.trim().toLowerCase();
      setState(() => _debouncedQuery = q);
      if (q.length >= 2) {
        ref.read(socialGraphProvider.notifier).searchRemote(q);
      }
    });
  }

  void _applySearchChip(String term) {
    HapticFeedback.selectionClick();
    _debounce?.cancel();
    _controller.text = term;
    final q = term.trim().toLowerCase();
    setState(() => _debouncedQuery = q);
    if (q.length >= 2) {
      ref.read(socialGraphProvider.notifier).searchRemote(q);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final users = ref.watch(socialGraphProvider.select((g) => g.users));
    final recentSearches = ref.watch(
      socialGraphProvider.select((g) => g.recentSearches),
    );

    final matchingUsers = _debouncedQuery.isEmpty
        ? users
        : users.where((u) {
            return u.name.toLowerCase().contains(_debouncedQuery) ||
                u.username.toLowerCase().contains(_debouncedQuery) ||
                u.bio.toLowerCase().contains(_debouncedQuery);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Find Friends')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxContentWidth,
            ),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppTextField(
                          controller: _controller,
                          label: 'Search walkers',
                          hint: 'Search by name or @username',
                          prefixIcon: Icons.search_rounded,
                          textInputAction: TextInputAction.search,
                          suffix: _controller.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _debounce?.cancel();
                                    _controller.clear();
                                    setState(() => _debouncedQuery = '');
                                  },
                                  icon: Icon(
                                    Icons.close_rounded,
                                    color: colors.textMuted,
                                  ),
                                )
                              : null,
                          onChanged: _onQueryChanged,
                          onSubmitted: (value) {
                            _debounce?.cancel();
                            ref
                                .read(socialGraphProvider.notifier)
                                .addRecentSearch(value);
                            setState(
                              () => _debouncedQuery = value.trim().toLowerCase(),
                            );
                          },
                        ),
                        if (recentSearches.isNotEmpty &&
                            _debouncedQuery.isEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text('Recent searches', style: textTheme.titleMedium),
                          const SizedBox(height: AppSpacing.xs),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: recentSearches.map((term) {
                              return InputChip(
                                key: ValueKey('recent_$term'),
                                label: Text(term),
                                onPressed: () => _applySearchChip(term),
                                onDeleted: () {
                                  HapticFeedback.selectionClick();
                                  ref
                                      .read(socialGraphProvider.notifier)
                                      .removeRecentSearch(term);
                                },
                              );
                            }).toList(),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          _debouncedQuery.isEmpty
                              ? 'Suggested walkers'
                              : 'Results (${matchingUsers.length})',
                          style: textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                ),
                if (matchingUsers.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Text(
                            'No walkers matched "$_debouncedQuery". Try another name!',
                            textAlign: TextAlign.center,
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    sliver: SliverList.builder(
                      itemCount: matchingUsers.length,
                      itemBuilder: (context, index) {
                        final user = matchingUsers[index];
                        return Padding(
                          key: ValueKey('search_user_${user.id}'),
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: _SearchUserRow(user: user),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchUserRow extends ConsumerWidget {
  const _SearchUserRow({required this.user});

  final SocialUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final heroTag = 'search-avatar-${user.id}';

    return Card(
      child: InkWell(
        borderRadius: AppRadius.cardBorderRadius,
        onTap: () => context.push(
          AppRoutes.userProfilePath(user.id, heroTag: heroTag),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              Hero(
                tag: heroTag,
                child: Material(
                  type: MaterialType.transparency,
                  child: AvatarFlameBadge(
                    initial: user.initial,
                    streakDays: user.streakDays,
                    accent: user.accent,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (user.isPrivate) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.lock_rounded,
                            size: 14,
                            color: context.appColors.textMuted,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      '@${user.username} • ${user.streakDays}d streak',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              FollowMorphButton(
                status: user.followStatus,
                isPrivate: user.isPrivate,
                onPressed: () => ref
                    .read(socialGraphProvider.notifier)
                    .toggleFollow(user.id),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
