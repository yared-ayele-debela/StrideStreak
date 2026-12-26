import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/mock/mock_data.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/share_card_exporter.dart';
import '../../domain/share_card_models.dart';
import '../widgets/share_milestone_sheet.dart';
import '../widgets/streak_card_widget.dart';

/// Share Card preview screen with theme carousel (PageView + dots + scale-up),
/// Story / Square format toggle, real RepaintBoundary PNG export at pixelRatio 3,
/// share_plus sharing, gal gallery save, and milestone debug sheet trigger.
class ShareCardPreviewScreen extends ConsumerStatefulWidget {
  const ShareCardPreviewScreen({
    super.key,
    this.username = MockData.defaultUsername,
    this.initialStreakDays = 45,
    this.weeklySteps = 54320,
    this.avatarBytes,
  });

  final String username;
  final int initialStreakDays;
  final int weeklySteps;
  final Uint8List? avatarBytes;

  @override
  ConsumerState<ShareCardPreviewScreen> createState() =>
      _ShareCardPreviewScreenState();
}

class _ShareCardPreviewScreenState
    extends ConsumerState<ShareCardPreviewScreen> {
  final GlobalKey _captureBoundaryKey = GlobalKey();
  late final PageController _pageController;

  ShareCardFormat _format = ShareCardFormat.story;
  int _selectedThemeIndex = 0;
  late int _streakDays;
  bool _isWorking = false;

  ShareCardTheme get _selectedTheme =>
      ShareCardTheme.values[_selectedThemeIndex];

  @override
  void initState() {
    super.initState();
    _streakDays = widget.initialStreakDays;
    _pageController = PageController(viewportFraction: 0.78);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleShare() async {
    setState(() => _isWorking = true);
    try {
      final exporter = ref.read(shareCardExporterProvider);
      final bytes = await exporter.captureHighResPng(
        _captureBoundaryKey,
        pixelRatio: 3.0,
      );
      await exporter.sharePng(bytes, streakDays: _streakDays);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share preview ready ($error)')),
        );
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _handleSave() async {
    setState(() => _isWorking = true);
    try {
      final exporter = ref.read(shareCardExporterProvider);
      final bytes = await exporter.captureHighResPng(
        _captureBoundaryKey,
        pixelRatio: 3.0,
      );
      await exporter.saveToGallery(bytes);
      if (mounted) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved ${_format.resolutionLabel} PNG to your gallery!',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save to gallery: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }

  void _openMilestoneDebugPicker() {
    HapticFeedback.mediumImpact();
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.card),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Trigger Milestone Sheet',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Preview the "Share your milestone" celebration sheet for 7, 30, or 100 days.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.center,
                  children: kShareableMilestones.map((days) {
                    return ActionChip(
                      label: Text('$days Days'),
                      avatar: Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: colors.streakOrange,
                      ),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        showShareMilestoneSheet(
                          context,
                          milestoneDays: days,
                          onShareNow: () {
                            setState(() => _streakDays = days);
                          },
                        );
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final themes = ShareCardTheme.values;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Share Streak Card'),
        actions: [
          IconButton(
            tooltip: 'Trigger milestone sheet',
            onPressed: _openMilestoneDebugPicker,
            icon: Icon(
              Icons.auto_awesome_rounded,
              color: colors.streakOrange,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Off-screen RepaintBoundary at exact logical dimensions so
          // toImage(pixelRatio: 3) renders 1080x1920 or 1080x1080 PNG bytes.
          Positioned(
            left: -4000,
            top: 0,
            child: RepaintBoundary(
              key: _captureBoundaryKey,
              child: StreakCardWidget(
                format: _format,
                theme: _selectedTheme,
                username: widget.username,
                streakDays: _streakDays,
                weeklySteps: widget.weeklySteps,
                avatarBytes: widget.avatarBytes,
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.maxContentWidth,
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                        vertical: AppSpacing.xs,
                      ),
                      child: SegmentedButton<ShareCardFormat>(
                        segments: const [
                          ButtonSegment(
                            value: ShareCardFormat.story,
                            label: Text('Story 9:16'),
                            icon: Icon(Icons.crop_portrait_rounded),
                          ),
                          ButtonSegment(
                            value: ShareCardFormat.square,
                            label: Text('Square 1:1'),
                            icon: Icon(Icons.crop_square_rounded),
                          ),
                        ],
                        selected: {_format},
                        onSelectionChanged: (selection) {
                          HapticFeedback.selectionClick();
                          setState(() => _format = selection.first);
                        },
                      ),
                    ),
                    Text(
                      '${_selectedTheme.label} • ${_format.resolutionLabel}',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: themes.length,
                        onPageChanged: (index) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedThemeIndex = index);
                        },
                        itemBuilder: (context, index) {
                          final theme = themes[index];
                          final isSelected = index == _selectedThemeIndex;
                          return AnimatedScale(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            scale: isSelected ? 1.0 : 0.9,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 220),
                              opacity: isSelected ? 1.0 : 0.72,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.contain,
                                    child: StreakCardWidget(
                                      format: _format,
                                      theme: theme,
                                      username: widget.username,
                                      streakDays: _streakDays,
                                      weeklySteps: widget.weeklySteps,
                                      avatarBytes: widget.avatarBytes,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    PageIndicator(
                      count: themes.length,
                      currentIndex: _selectedThemeIndex,
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PrimaryButton(
                            label: 'Share',
                            isLoading: _isWorking,
                            icon: Icon(
                              Icons.ios_share_rounded,
                              color: colors.onBrand,
                              size: AppSizes.iconSm,
                            ),
                            onPressed: _isWorking ? null : _handleShare,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          SecondaryButton(
                            label: 'Save to Gallery',
                            uppercase: false,
                            icon: Icon(
                              Icons.download_rounded,
                              color: colors.skyBlue,
                              size: AppSizes.iconSm,
                            ),
                            onPressed: _isWorking ? null : _handleSave,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
