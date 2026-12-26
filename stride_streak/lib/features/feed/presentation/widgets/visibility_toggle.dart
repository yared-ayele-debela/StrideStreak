import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/theme.dart';
import '../../domain/feed_models.dart';

/// Public / Followers visibility selector used on the Create Post screen.
class VisibilityToggle extends StatelessWidget {
  const VisibilityToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final PostVisibility value;
  final ValueChanged<PostVisibility> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Text(
            'Who can see this post?',
            style: textTheme.bodySmall?.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _VisibilityOption(
                icon: Icons.public_rounded,
                title: 'Public',
                subtitle: 'Following & Discover',
                selected: value == PostVisibility.public,
                enabled: enabled,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(PostVisibility.public);
                },
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _VisibilityOption(
                icon: Icons.people_alt_rounded,
                title: 'Followers',
                subtitle: 'Only your crew',
                selected: value == PostVisibility.followers,
                enabled: enabled,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onChanged(PostVisibility.followers);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _VisibilityOption extends StatelessWidget {
  const _VisibilityOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = selected ? colors.skyBlue : colors.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      label: '$title visibility, $subtitle',
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: selected
                ? colors.skyBlue.withValues(alpha: 0.12)
                : colors.surface,
            borderRadius: AppRadius.inputBorderRadius,
            border: Border.all(
              color: selected ? colors.skyBlue : colors.border,
              width: selected
                  ? AppSizes.borderWidthThick
                  : AppSizes.borderWidth,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: selected
                      ? colors.skyBlue
                      : colors.background,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: AppSizes.iconSm,
                  color: selected ? colors.onBrand : accent,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        fontSize: 14,
                        color: selected ? colors.skyBlue : colors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
