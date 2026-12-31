import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/result.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/challenges_repository.dart';

/// Opens the challenge invite share sheet with WhatsApp & Copy Link actions
/// displaying the live HTTPS `share_url` (or `stridestreak://challenge/{id}` fallback).
Future<void> showChallengeInviteShareSheet(
  BuildContext context, {
  required String challengeId,
  required String challengeName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.appColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (sheetContext) {
      return ChallengeInviteShareSheet(
        challengeId: challengeId,
        challengeName: challengeName,
      );
    },
  );
}

class ChallengeInviteShareSheet extends ConsumerStatefulWidget {
  const ChallengeInviteShareSheet({
    super.key,
    required this.challengeId,
    required this.challengeName,
  });

  final String challengeId;
  final String challengeName;

  @override
  ConsumerState<ChallengeInviteShareSheet> createState() =>
      _ChallengeInviteShareSheetState();
}

class _ChallengeInviteShareSheetState
    extends ConsumerState<ChallengeInviteShareSheet> {
  String? _serverShareUrl;

  String get _inviteLink =>
      (_serverShareUrl != null && _serverShareUrl!.isNotEmpty)
          ? _serverShareUrl!
          : 'stridestreak://challenge/${widget.challengeId}';

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_fetchShareLink);
  }

  Future<void> _fetchShareLink() async {
    final config = ref.read(appConfigProvider);
    final user = ref.read(authControllerProvider).value?.user;
    final numericId = int.tryParse(widget.challengeId);
    if (config.useMocks || user == null || numericId == null) return;

    final res = await ref
        .read(challengesRepositoryProvider)
        .getShareLink(numericId);
    if (!mounted) return;
    if (res case Success(data: final link) when link.webUrl.isNotEmpty) {
      setState(() => _serverShareUrl = link.webUrl);
    }
  }

  Future<void> _shareWhatsApp(BuildContext context) async {
    HapticFeedback.mediumImpact();
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              'Join my StrideStreak walking challenge "${widget.challengeName}"! $_inviteLink',
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Prepared WhatsApp invite: $_inviteLink')),
        );
      }
    }
  }

  Future<void> _copyLink(BuildContext context) async {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.maybeOf(context);
    Navigator.of(context).pop();
    try {
      await Clipboard.setData(ClipboardData(text: _inviteLink));
    } catch (_) {
      // Ignore platform clipboard errors in headless environments.
    }
    messenger?.showSnackBar(
      SnackBar(
        content: Text('Copied $_inviteLink'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final challengeName = widget.challengeName;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderLip,
                  borderRadius: AppRadius.fullBorderRadius,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Invite Friends',
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Share this link to challenge friends in "$challengeName".',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: AppRadius.inputBorderRadius,
                border: Border.all(
                  color: colors.border,
                  width: AppSizes.borderWidth,
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.link_rounded, color: colors.skyBlue, size: 20),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      _inviteLink,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'Share on WhatsApp',
              icon: Icon(
                Icons.chat_rounded,
                color: colors.onBrand,
                size: AppSizes.iconSm,
              ),
              onPressed: () => _shareWhatsApp(context),
            ),
            const SizedBox(height: AppSpacing.sm),
            SecondaryButton(
              label: 'Copy link',
              uppercase: false,
              icon: Icon(
                Icons.copy_rounded,
                color: colors.skyBlue,
                size: AppSizes.iconSm,
              ),
              onPressed: () => _copyLink(context),
            ),
          ],
        ),
      ),
    );
  }
}
