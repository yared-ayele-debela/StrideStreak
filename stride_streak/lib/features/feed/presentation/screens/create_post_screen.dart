import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/result.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../data/feed_repository.dart';
import '../../domain/feed_models.dart';
import '../providers/feed_controller.dart';
import '../widgets/create_post_photo_picker.dart';
import '../widgets/visibility_toggle.dart';

/// Screen for composing a new feed post with photo picker/camera, caption field,
/// Public / Followers visibility toggle, and a fake upload progress bar.
class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({
    super.key,
    this.uploadStepDelay = const Duration(milliseconds: 240),
  });

  final Duration uploadStepDelay;

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  static const int _captionMaxLength = 500;

  final ImagePicker _imagePicker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();

  Uint8List? _photoBytes;
  String _photoFilename = 'post.jpg';
  PostPhotoTheme _selectedTheme = PostPhotoTheme.goldenHour;
  bool _hasSelectedPhoto = true;
  PostVisibility _visibility = PostVisibility.public;

  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String? _captionError;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _photoBytes = bytes;
        _photoFilename = picked.name.isNotEmpty ? picked.name : 'post.jpg';
        _hasSelectedPhoto = true;
      });
    } on PlatformException catch (_) {
      _showPickerFallbackMessage();
    } on MissingPluginException catch (_) {
      _showPickerFallbackMessage();
    } catch (_) {
      _showPickerFallbackMessage();
    }
  }

  void _showPickerFallbackMessage() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Camera/gallery isn\'t available here—pick a mock trail scene instead!',
        ),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handlePost() async {
    FocusScope.of(context).unfocus();
    final caption = _captionController.text.trim();
    if (caption.isEmpty && _photoBytes == null) {
      HapticFeedback.heavyImpact();
      setState(() => _captionError = 'Write a quick caption about your walk');
      return;
    }

    setState(() {
      _captionError = null;
      _isUploading = true;
      _uploadProgress = 0.1;
    });

    final useLiveApi = ref.read(authControllerProvider).value?.user != null &&
        !ref.read(appConfigProvider).useMocks;

    if (useLiveApi) {
      final res = await ref.read(feedApiRepositoryProvider).createPost(
            caption: caption,
            visibility: _visibility == PostVisibility.public
                ? 'public'
                : 'followers',
            imageBytes: _photoBytes,
            filename: _photoFilename,
            onSendProgress: (sent, total) {
              if (!mounted || total <= 0) return;
              setState(() => _uploadProgress = (sent / total).clamp(0.1, 1.0));
            },
          );
      if (!mounted) return;

      switch (res) {
        case Success(data: final created):
          setState(() => _uploadProgress = 1.0);
          ref
              .read(feedControllerProvider.notifier)
              .prependServerPost(created, localPhotoBytes: _photoBytes);
        case Failure(error: final error):
          setState(() {
            _isUploading = false;
            _uploadProgress = 0.0;
          });
          HapticFeedback.heavyImpact();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error.message)),
          );
          return;
      }
    } else {
      for (final step in const [0.46, 0.78, 1.0]) {
        await Future<void>.delayed(widget.uploadStepDelay);
        if (!mounted) return;
        setState(() => _uploadProgress = step);
      }

      await Future<void>.delayed(const Duration(milliseconds: 140));
      if (!mounted) return;

      ref.read(feedControllerProvider.notifier).createPost(
            caption: caption,
            visibility: _visibility,
            photoBytes: _photoBytes,
            photoTheme: _selectedTheme,
          );
    }

    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _visibility == PostVisibility.public
              ? 'Walk shared to Following & Discover!'
              : 'Walk shared with your followers!',
        ),
        duration: const Duration(seconds: 2),
      ),
    );

    if (context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final charCount = _captionController.text.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Post'),
        leading: IconButton(
          tooltip: 'Close',
          onPressed: _isUploading ? null : () => context.pop(),
          icon: const Icon(Icons.close_rounded),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: AppSpacing.screenPadding,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CreatePostPhotoPicker(
                    photoBytes: _photoBytes,
                    selectedTheme: _selectedTheme,
                    hasSelectedPhoto: _hasSelectedPhoto,
                    enabled: !_isUploading,
                    onPickGallery: () => _pickPhoto(ImageSource.gallery),
                    onPickCamera: () => _pickPhoto(ImageSource.camera),
                    onSelectPresetTheme: (theme) {
                      setState(() {
                        _photoBytes = null;
                        _selectedTheme = theme;
                        _hasSelectedPhoto = true;
                      });
                    },
                    onClearPhoto: () {
                      setState(() {
                        _photoBytes = null;
                        _hasSelectedPhoto = false;
                      });
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _captionController,
                    label: 'Caption',
                    hint: 'How did today\'s walk feel?',
                    errorText: _captionError,
                    enabled: !_isUploading,
                    maxLines: 4,
                    minLines: 3,
                    maxLength: _captionMaxLength,
                    textInputAction: TextInputAction.newline,
                    onChanged: (_) {
                      if (_captionError != null) {
                        setState(() => _captionError = null);
                      } else {
                        setState(() {});
                      }
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxs),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$charCount / $_captionMaxLength',
                        style: textTheme.bodySmall,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  VisibilityToggle(
                    value: _visibility,
                    enabled: !_isUploading,
                    onChanged: (next) => setState(() => _visibility = next),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_isUploading) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _uploadProgress >= 1.0
                                        ? 'Finishing up...'
                                        : 'Uploading your walk...',
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                                Text(
                                  '${(_uploadProgress * 100).round()}%',
                                  style: textTheme.titleMedium?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            ProgressBar(
                              progress: _uploadProgress,
                              fillColor: colors.primary,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  PrimaryButton(
                    label: _isUploading ? 'Posting...' : 'Post',
                    isLoading: _isUploading,
                    icon: Icon(
                      Icons.send_rounded,
                      color: colors.onBrand,
                      size: AppSizes.iconSm,
                    ),
                    onPressed: _isUploading ? null : _handlePost,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
