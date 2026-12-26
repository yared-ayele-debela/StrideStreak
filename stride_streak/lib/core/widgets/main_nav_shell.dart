import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cheers/presentation/providers/cheers_controller.dart';
import '../theme/theme.dart';

/// Persistent bottom navigation shell powered by [StatefulShellRoute].
class MainNavShell extends ConsumerWidget {
  const MainNavShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onTap(int index) {
    HapticFeedback.selectionClick();
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final unreadCheers = ref.watch(cheersUnreadCountProvider);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: colors.background,
          border: Border(
            top: BorderSide(
              color: colors.border,
              width: AppSizes.borderWidthThick,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: AppSizes.bottomNavHeight,
            child: Row(
              children: [
                _NavTabItem(
                  label: 'Home',
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home_rounded,
                  selected: navigationShell.currentIndex == 0,
                  activeColor: colors.primary,
                  inactiveColor: colors.textMuted,
                  textTheme: textTheme,
                  onTap: () => _onTap(0),
                ),
                _NavTabItem(
                  label: 'Feed',
                  icon: Icons.dynamic_feed_outlined,
                  activeIcon: Icons.dynamic_feed_rounded,
                  selected: navigationShell.currentIndex == 1,
                  activeColor: colors.skyBlue,
                  inactiveColor: colors.textMuted,
                  textTheme: textTheme,
                  onTap: () => _onTap(1),
                ),
                _NavTabItem(
                  label: 'Leaderboard',
                  icon: Icons.emoji_events_outlined,
                  activeIcon: Icons.emoji_events_rounded,
                  selected: navigationShell.currentIndex == 2,
                  activeColor: colors.streakOrange,
                  inactiveColor: colors.textMuted,
                  textTheme: textTheme,
                  onTap: () => _onTap(2),
                ),
                _NavTabItem(
                  label: 'Profile',
                  icon: Icons.person_outline_rounded,
                  activeIcon: Icons.person_rounded,
                  selected: navigationShell.currentIndex == 3,
                  activeColor: colors.primary,
                  inactiveColor: colors.textMuted,
                  textTheme: textTheme,
                  badgeCount: unreadCheers,
                  onTap: () => _onTap(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.textTheme,
    required this.onTap,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final TextTheme textTheme;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final tint = selected ? activeColor : inactiveColor;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: badgeCount > 0 ? '$label tab, $badgeCount unread' : '$label tab',
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.cardBorderRadius,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xxs,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? activeColor.withValues(alpha: 0.14)
                            : colors.background.withValues(alpha: 0),
                        borderRadius: AppRadius.fullBorderRadius,
                      ),
                      child: Icon(
                        selected ? activeIcon : icon,
                        size: AppSizes.iconMd,
                        color: tint,
                      ),
                    ),
                    if (badgeCount > 0)
                      Positioned(
                        right: 4,
                        top: -2,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                            color: colors.error,
                            borderRadius: AppRadius.fullBorderRadius,
                            border: Border.all(
                              color: colors.background,
                              width: 1.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            badgeCount > 9 ? '9+' : '$badgeCount',
                            style: textTheme.labelMedium?.copyWith(
                              fontSize: 10,
                              height: 1.0,
                              color: colors.onBrand,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: tint,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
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
