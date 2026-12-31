import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/feed_models.dart';
import 'post_photo_view.dart';

/// Photo preview and Gallery/Camera picker section for the Create Post screen.
class CreatePostPhotoPicker extends StatelessWidget {
  const CreatePostPhotoPicker({
    super.key,
    required this.photoBytes,
    required this.selectedTheme,
    required this.hasSelectedPhoto,
    required this.onPickGallery,
    required this.onPickCamera,
    required this.onSelectPresetTheme,
    required this.onClearPhoto,
    this.enabled = true,
  });

  final Uint8List? photoBytes;
  final PostPhotoTheme selectedTheme;
  final bool hasSelectedPhoto;
  final VoidCallback onPickGallery;
  final VoidCallback onPickCamera;
  final ValueChanged<PostPhotoTheme> onSelectPresetTheme;
  final VoidCallback onClearPhoto;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasSelectedPhoto)
          Stack(
            children: [
              PostPhotoView(
                photoTheme: selectedTheme,
                photoBytes: photoBytes,
                locationLabel: photoBytes != null
                    ? 'Selected from device'
                    : _themeLabel(selectedTheme),
              ),
              Positioned(
                top: AppSpacing.xs,
                right: AppSpacing.xs,
                child: Material(
                  color: AppColors.darkBackground.withValues(alpha: 0.72),
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Remove photo',
                    onPressed: enabled ? onClearPhoto : null,
                    icon: Icon(
                      Icons.close_rounded,
                      size: AppSizes.iconSm,
                      color: colors.onBrand,
                    ),
                  ),
                ),
              ),
            ],
          )
        else
          Container(
            height: 184,
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.cardBorderRadius,
              border: Border.all(
                color: colors.border,
                width: AppSizes.borderWidthThick,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: AppSizes.avatarMd,
                  height: AppSizes.avatarMd,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add_a_photo_rounded,
                    size: AppSizes.iconMd,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Add a snapshot from your walk',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Pick from gallery or snap a photo to share',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'Gallery',
                uppercase: false,
                height: 46,
                icon: Icon(
                  Icons.photo_library_rounded,
                  size: AppSizes.iconSm,
                  color: colors.skyBlue,
                ),
                onPressed: enabled ? onPickGallery : null,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SecondaryButton(
                label: 'Camera',
                uppercase: false,
                height: 46,
                icon: Icon(
                  Icons.camera_alt_rounded,
                  size: AppSizes.iconSm,
                  color: colors.primary,
                ),
                onPressed: enabled ? onPickCamera : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _themeLabel(PostPhotoTheme theme) {
    switch (theme) {
      case PostPhotoTheme.sunrisePark:
        return 'Sunrise Park';
      case PostPhotoTheme.coastalTrail:
        return 'Coastal Trail';
      case PostPhotoTheme.cityBridge:
        return 'City Bridge';
      case PostPhotoTheme.forestPath:
        return 'Forest Path';
      case PostPhotoTheme.goldenHour:
        return 'Golden Hour';
      case PostPhotoTheme.mountainRidge:
        return 'Mountain Ridge';
    }
  }
}
