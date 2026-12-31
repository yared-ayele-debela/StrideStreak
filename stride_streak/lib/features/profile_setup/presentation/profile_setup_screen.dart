import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/network/app_exception.dart';
import '../../../core/network/result.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/data/avatar_compressor.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/username_check_controller.dart';
import '../domain/user_profile.dart';
import 'profile_setup_controller.dart';

/// Three-step onboarding profile setup:
/// 1) Username & avatar picker, 2) Short bio with counter, 3) Daily step goal.
class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  static const int _totalSteps = 3;
  static const int _bioMaxLength = 140;
  static const int _minSteps = 2000;
  static const int _maxSteps = 20000;
  static const List<int> _presetStepGoals = [5000, 8000, 10000, 12000];
  static final RegExp _usernamePattern = RegExp(r'^[a-zA-Z0-9_]+$');

  final PageController _pageController = PageController();
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;

  int _step = 0;
  int _previousStepGoal = 8000;
  String? _usernameError;
  double? _avatarUploadProgress;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final initialProfile = ref.read(profileSetupProvider);
    _usernameController = TextEditingController(text: initialProfile.username);
    _bioController = TextEditingController(text: initialProfile.bio);
    _previousStepGoal = initialProfile.dailyStepGoal;
  }

  @override
  void dispose() {
    _pageController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  bool _validateUsername() {
    final trimmed = _usernameController.text.trim();
    String? error;

    if (trimmed.isEmpty) {
      error = 'Choose a username so friends can find you';
    } else if (trimmed.length < 3) {
      error = 'Username must be at least 3 characters';
    } else if (!_usernamePattern.hasMatch(trimmed)) {
      error = 'Use only letters, numbers, and underscores';
    }

    setState(() => _usernameError = error);
    return error == null;
  }

  void _goToStep(int target) {
    FocusScope.of(context).unfocus();
    setState(() => _step = target);
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleBack() {
    HapticFeedback.selectionClick();
    if (_step > 0) {
      _goToStep(_step - 1);
    } else {
      context.go(AppRoutes.auth);
    }
  }

  Future<void> _handleContinue() async {
    FocusScope.of(context).unfocus();

    if (_step == 0) {
      if (!_validateUsername()) {
        HapticFeedback.heavyImpact();
        return;
      }
      final usernameCheck = ref.read(usernameCheckControllerProvider);
      if (usernameCheck.isUnavailable && usernameCheck.errorMessage != null) {
        setState(() => _usernameError = usernameCheck.errorMessage);
        HapticFeedback.heavyImpact();
        return;
      }
      ref
          .read(profileSetupProvider.notifier)
          .setUsername(_usernameController.text);
      _goToStep(1);
      return;
    }

    if (_step == 1) {
      ref.read(profileSetupProvider.notifier).setBio(_bioController.text);
      _goToStep(2);
      return;
    }

    final hasAuthSession = ref.read(authControllerProvider).value?.user != null;
    if (hasAuthSession) {
      setState(() => _isSubmitting = true);
      final profile = ref.read(profileSetupProvider);
      final result = await ref
          .read(authControllerProvider.notifier)
          .completeOnboarding(
            username: profile.username,
            dailyGoal: profile.dailyStepGoal,
            bio: profile.bio,
          );
      if (!mounted) return;
      setState(() => _isSubmitting = false);

      if (result case Failure(error: final err)) {
        HapticFeedback.heavyImpact();
        if (err is ValidationException) {
          final usernameServerError = err.firstErrorFor('username');
          if (usernameServerError != null) {
            setState(() => _usernameError = usernameServerError);
            _goToStep(0);
            return;
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
        return;
      }
    }

    if (!mounted) return;
    context.go(AppRoutes.permissions);
  }

  void _skipBio() {
    HapticFeedback.selectionClick();
    _bioController.clear();
    ref.read(profileSetupProvider.notifier).setBio('');
    _goToStep(2);
  }

  void _updateStepGoal(int nextGoal, {bool triggerHaptic = true}) {
    final current = ref.read(profileSetupProvider).dailyStepGoal;
    if (current == nextGoal) return;
    if (triggerHaptic) {
      HapticFeedback.selectionClick();
    }
    setState(() => _previousStepGoal = current);
    ref.read(profileSetupProvider.notifier).setDailyStepGoal(nextGoal);
  }

  Future<void> _pickAvatar(ImageSource source) async {
    Navigator.of(context).pop();
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      final previewBytes = await AvatarCompressor.compress(rawBytes);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ref.read(profileSetupProvider.notifier).setAvatarBytes(previewBytes);

      if (ref.read(authControllerProvider).value?.user != null) {
        setState(() => _avatarUploadProgress = 0.05);
        final res = await ref.read(authControllerProvider.notifier).uploadAvatar(
              rawBytes: rawBytes,
              onProgress: (p) {
                if (mounted) setState(() => _avatarUploadProgress = p);
              },
            );
        if (!mounted) return;
        setState(() => _avatarUploadProgress = null);
        if (res case Failure(error: final err)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(err.message)),
          );
        }
      }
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
          'Photo picker is unavailable on this device. Using your initial avatar instead.',
        ),
      ),
    );
  }

  void _showAvatarPickerSheet(bool hasAvatar) {
    HapticFeedback.lightImpact();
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
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: AppRadius.fullBorderRadius,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Profile photo',
                  style: textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.md),
                _SheetOptionTile(
                  icon: Icons.photo_library_outlined,
                  iconColor: colors.skyBlue,
                  label: 'Choose from gallery',
                  onTap: () => _pickAvatar(ImageSource.gallery),
                ),
                const SizedBox(height: AppSpacing.xs),
                _SheetOptionTile(
                  icon: Icons.camera_alt_outlined,
                  iconColor: colors.primary,
                  label: 'Take a photo',
                  onTap: () => _pickAvatar(ImageSource.camera),
                ),
                if (hasAvatar) ...[
                  const SizedBox(height: AppSpacing.xs),
                  _SheetOptionTile(
                    icon: Icons.delete_outline_rounded,
                    iconColor: colors.error,
                    label: 'Remove photo',
                    textColor: colors.error,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      HapticFeedback.selectionClick();
                      ref
                          .read(profileSetupProvider.notifier)
                          .setAvatarBytes(null);
                    },
                  ),
                ],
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
    final profile = ref.watch(profileSetupProvider);
    final progress = (_step + 1) / _totalSteps;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: _handleBack,
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: colors.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(child: ProgressBar(progress: progress)),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${_step + 1}/$_totalSteps',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildUsernameAndAvatarStep(context, profile),
                  _buildBioStep(context),
                  _buildStepGoalStep(context, profile),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PrimaryButton(
                      label: _step == _totalSteps - 1
                          ? 'Lock In Goal'
                          : 'Continue',
                      isLoading: _isSubmitting,
                      onPressed: _isSubmitting ? null : _handleContinue,
                    ),
                    if (_step == 1) ...[
                      const SizedBox(height: AppSpacing.xs),
                      TextButton(
                        onPressed: _skipBio,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        child: Text(
                          'Skip for now',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.textMuted,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepScrollContainer({required Widget child}) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: AppSpacing.screenPadding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - (AppSpacing.md * 2),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUsernameAndAvatarStep(
    BuildContext context,
    UserProfile profile,
  ) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final hasAvatar = profile.avatarBytes != null;
    final usernameCheck = ref.watch(usernameCheckControllerProvider);
    final effectiveUsernameError = _usernameError ??
        (usernameCheck.isUnavailable ? usernameCheck.errorMessage : null);

    return _buildStepScrollContainer(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Set up your profile',
            textAlign: TextAlign.center,
            style: textTheme.headlineLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Pick a walking handle and a photo so friends can cheer you on.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          Center(
            child: Column(
              children: [
                AvatarView(
                  size: 116,
                  imageBytes: profile.avatarBytes,
                  username: profile.username,
                  showEditBadge: true,
                  onTap: () => _showAvatarPickerSheet(hasAvatar),
                )
                    .animate()
                    .scale(
                      begin: const Offset(0.9, 0.9),
                      end: const Offset(1, 1),
                      duration: 380.ms,
                      curve: Curves.easeOutBack,
                    )
                    .fadeIn(duration: 240.ms),
                const SizedBox(height: AppSpacing.xs),
                if (_avatarUploadProgress != null) ...[
                  SizedBox(
                    width: 140,
                    child: ProgressBar(progress: _avatarUploadProgress!),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                TextButton(
                  onPressed: () => _showAvatarPickerSheet(hasAvatar),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: colors.skyBlue,
                  ),
                  child: Text(
                    hasAvatar ? 'Change photo' : 'Add a profile photo',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.skyBlue,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            controller: _usernameController,
            label: 'Username',
            hint: 'e.g. sunny_strider',
            prefixIcon: Icons.alternate_email_rounded,
            maxLength: 20,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.username],
            errorText: effectiveUsernameError,
            onChanged: (value) {
              if (_usernameError != null) {
                setState(() => _usernameError = null);
              }
              ref.read(profileSetupProvider.notifier).setUsername(value);
              if (ref.read(authControllerProvider).value?.user != null) {
                ref
                    .read(usernameCheckControllerProvider.notifier)
                    .onUsernameChanged(value);
              }
            },
            onSubmitted: (_) => _handleContinue(),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '3–20 characters. Letters, numbers, and underscores only.',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildBioStep(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final bioLength = _bioController.text.length;
    final counterColor = bioLength >= _bioMaxLength
        ? colors.error
        : (bioLength >= _bioMaxLength - 20
              ? colors.streakOrange
              : colors.textMuted);

    return _buildStepScrollContainer(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: colors.skyBlue.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.edit_note_rounded,
                size: 38,
                color: colors.skyBlue,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'What keeps you moving?',
            textAlign: TextAlign.center,
            style: textTheme.headlineLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Write a short bio for your walking club and weekly league card.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          AppTextField(
            controller: _bioController,
            label: 'Short bio',
            hint: 'Morning coffee walks, dog parks, and chasing a 30-day streak.',
            maxLines: 4,
            minLines: 3,
            maxLength: _bioMaxLength,
            textInputAction: TextInputAction.newline,
            onChanged: (value) {
              setState(() {});
              ref.read(profileSetupProvider.notifier).setBio(value);
            },
          ),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Optional — editable anytime',
                  style: textTheme.bodySmall,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                '$bioLength / $_bioMaxLength',
                style: textTheme.bodySmall?.copyWith(
                  color: counterColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepGoalStep(BuildContext context, UserProfile profile) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final goal = profile.dailyStepGoal;
    final formatter = NumberFormat.decimalPattern();
    final paceMeta = _paceMetadata(goal, colors);

    return _buildStepScrollContainer(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Set your daily step goal',
            textAlign: TextAlign.center,
            style: textTheme.headlineLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Hit this number every day to keep your flame roaring.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.lg,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.cardBorderRadius,
              border: Border.all(color: colors.border, width: 2),
            ),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: _previousStepGoal.toDouble(),
                    end: goal.toDouble(),
                  ),
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedValue, _) {
                    return Text(
                      formatter.format(animatedValue.round()),
                      style: textTheme.headlineLarge?.copyWith(
                        fontSize: 44,
                        height: 1.05,
                        color: colors.primary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'steps / day',
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: paceMeta.color.withValues(alpha: 0.14),
                    borderRadius: AppRadius.fullBorderRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(paceMeta.icon, size: 18, color: paceMeta.color),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          paceMeta.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: paceMeta.color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            label: 'Daily step goal slider',
            value: '${formatter.format(goal)} steps',
            child: Slider(
              value: goal.toDouble(),
              min: _minSteps.toDouble(),
              max: _maxSteps.toDouble(),
              divisions: (_maxSteps - _minSteps) ~/ 500,
              onChanged: (raw) {
                final snapped = (raw / 500).round() * 500;
                _updateStepGoal(snapped);
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(formatter.format(_minSteps), style: textTheme.bodySmall),
                Text(formatter.format(_maxSteps), style: textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: _presetStepGoals.map((preset) {
              final selected = goal == preset;
              return _StepPresetChip(
                label: formatter.format(preset),
                selected: selected,
                onTap: () => _updateStepGoal(preset),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  _PaceMeta _paceMetadata(int steps, AppColorsExtension colors) {
    if (steps < 6000) {
      return _PaceMeta(
        label: 'Light & steady (~25 min)',
        icon: Icons.spa_rounded,
        color: colors.skyBlue,
      );
    }
    if (steps < 10000) {
      return _PaceMeta(
        label: 'Daily streak builder (~45 min)',
        icon: Icons.directions_walk_rounded,
        color: colors.primary,
      );
    }
    if (steps < 12000) {
      return _PaceMeta(
        label: 'Active strider (~75 min)',
        icon: Icons.local_fire_department_rounded,
        color: colors.streakOrange,
      );
    }
    return _PaceMeta(
      label: 'League contender (~95+ min)',
      icon: Icons.emoji_events_rounded,
      color: colors.goldLip,
    );
  }
}

class _PaceMeta {
  const _PaceMeta({
    required this.label,
    required this.icon,
    required this.color,
  });

  final String label;
  final IconData icon;
  final Color color;
}

class _StepPresetChip extends StatefulWidget {
  const _StepPresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_StepPresetChip> createState() => _StepPresetChipState();
}

class _StepPresetChipState extends State<_StepPresetChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: '${widget.label} steps preset',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.95 : 1.0,
          duration: const Duration(milliseconds: 90),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(minWidth: 84, minHeight: 48),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: widget.selected
                  ? colors.primary.withValues(alpha: 0.14)
                  : colors.background,
              borderRadius: AppRadius.fullBorderRadius,
              border: Border.all(
                color: widget.selected ? colors.primary : colors.border,
                width: 2,
              ),
              boxShadow: widget.selected
                  ? [
                      BoxShadow(
                        color: colors.primaryLip,
                        offset: const Offset(0, 2.5),
                      ),
                    ]
                  : [
                      BoxShadow(
                        color: colors.borderLip,
                        offset: const Offset(0, 2),
                      ),
                    ],
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                widget.label,
                style: textTheme.titleMedium?.copyWith(
                  color: widget.selected ? colors.primary : colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetOptionTile extends StatelessWidget {
  const _SheetOptionTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
    this.textColor,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.inputBorderRadius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: AppRadius.inputBorderRadius,
          border: Border.all(color: colors.border, width: 1.5),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: textColor ?? colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
