import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stride_streak/features/share/data/streak_share_service.dart';
import 'package:stride_streak/features/share/presentation/streak_card_widget.dart';

class ShareStreakScreen extends ConsumerStatefulWidget {
  const ShareStreakScreen({
    super.key,
    required this.username,
    required this.currentStreak,
    required this.weeklySteps,
  });

  final String username;
  final int currentStreak;
  final int weeklySteps;

  @override
  ConsumerState<ShareStreakScreen> createState() => _ShareStreakScreenState();
}

class _ShareStreakScreenState extends ConsumerState<ShareStreakScreen> {
  final _boundaryKey = GlobalKey();
  final _pageController = PageController(viewportFraction: .78);
  final _shareService = StreakShareService();
  StreakCardFormat _format = StreakCardFormat.story;
  StreakCardTheme _theme = StreakCardTheme.green;
  bool _working = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _captureAndShare() async {
    setState(() => _working = true);
    try {
      final bytes = await _shareService.capturePng(_boundaryKey);
      final file = await _shareService.writeTemporaryPng(
        bytes,
        'stridestreak-${DateTime.now().millisecondsSinceEpoch}',
      );
      await _shareService.share(
        file,
        text: '${widget.currentStreak} days strong on StrideStreak!',
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not share card: $error')));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _save() async {
    setState(() => _working = true);
    try {
      final bytes = await _shareService.capturePng(_boundaryKey);
      await _shareService.saveToGallery(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved to your photo library')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save card: $error')));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final themes = StreakCardTheme.values;
    final isStory = _format == StreakCardFormat.story;

    return Scaffold(
      appBar: AppBar(title: const Text('Share your streak')),
      body: Stack(
        children: [
          Positioned(
            left: -3000,
            top: 0,
            child: RepaintBoundary(
              key: _boundaryKey,
              child: StreakCardWidget(
                format: _format,
                theme: _theme,
                username: widget.username,
                currentStreak: widget.currentStreak,
                weeklySteps: widget.weeklySteps,
              ),
            ),
          ),
          Column(
            children: [
              const SizedBox(height: 8),
              SegmentedButton<StreakCardFormat>(
                segments: const [
                  ButtonSegment(
                    value: StreakCardFormat.story,
                    label: Text('Story'),
                    icon: Icon(Icons.crop_portrait),
                  ),
                  ButtonSegment(
                    value: StreakCardFormat.square,
                    label: Text('Square'),
                    icon: Icon(Icons.crop_square),
                  ),
                ],
                selected: {_format},
                onSelectionChanged: (value) {
                  setState(() => _format = value.first);
                },
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: themes.length,
                  onPageChanged: (index) =>
                      setState(() => _theme = themes[index]),
                  itemBuilder: (context, index) {
                    final theme = themes[index];
                    return AnimatedPadding(
                      duration: const Duration(milliseconds: 220),
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: theme == _theme ? 16 : 38,
                      ),
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 220),
                        scale: theme == _theme ? 1 : .92,
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final cardWidth = isStory ? 1080.0 : 1080.0;
                            final cardHeight = isStory ? 1920.0 : 1080.0;
                            final scale = [
                              constraints.maxWidth / cardWidth,
                              constraints.maxHeight / cardHeight,
                            ].reduce((a, b) => a < b ? a : b);
                            final previewWidth = cardWidth * scale;
                            final previewHeight = cardHeight * scale;
                            return Center(
                              child: SizedBox(
                                width: previewWidth,
                                height: previewHeight,
                                child: FittedBox(
                                  fit: BoxFit.fill,
                                  child: SizedBox(
                                    width: cardWidth,
                                    height: cardHeight,
                                    child: StreakCardWidget(
                                      format: _format,
                                      theme: theme,
                                      username: widget.username,
                                      currentStreak: widget.currentStreak,
                                      weeklySteps: widget.weeklySteps,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      onPressed: _working ? null : _captureAndShare,
                      icon: _working
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.share_rounded),
                      label: const Text('Share to WhatsApp / Instagram'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _working ? null : _save,
                      icon: const Icon(Icons.download_rounded),
                      label: const Text('Save to gallery'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
