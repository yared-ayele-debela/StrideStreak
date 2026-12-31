import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/app_exception.dart';
import '../../../../core/network/result.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../auth/data/avatar_compressor.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../auth/presentation/username_check_controller.dart';
import '../../../profile_setup/presentation/profile_setup_controller.dart';

/// Edit Profile screen for updating avatar, username, bio, and daily step goal.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;
  late int _dailyGoal;
  Uint8List? _avatarBytes;
  String? _usernameError;
  double? _avatarUploadProgress;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final current = ref.read(profileSetupProvider);
    _usernameController = TextEditingController(
      text: current.username.isEmpty ? 'Strider' : current.username,
    );
    _bioController = TextEditingController(text: current.bio);
    _dailyGoal = current.dailyStepGoal;
    _avatarBytes = current.avatarBytes;
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      final filename = picked.name.isNotEmpty ? picked.name : 'avatar.jpg';
      final rawBytes = await picked.readAsBytes();
      final previewBytes = await AvatarCompressor.compress(rawBytes);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() => _avatarBytes = previewBytes);
      ref.read(profileSetupProvider.notifier).setAvatarBytes(previewBytes);

      if (ref.read(authControllerProvider).value?.user != null) {
        setState(() => _avatarUploadProgress = 0.05);
        final res = await ref.read(authControllerProvider.notifier).uploadAvatar(
              rawBytes: rawBytes,
              filename: filename,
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
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile photo updated!')),
          );
        }
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Photo picker unavailable on this device.'),
        ),
      );
    }
  }

  Future<void> _save() async {
    final username = _usernameController.text.trim();
    if (username.length < 3) {
      setState(() => _usernameError = 'Username must be at least 3 characters');
      return;
    }

    final usernameCheck = ref.read(usernameCheckControllerProvider);
    if (usernameCheck.isUnavailable && usernameCheck.errorMessage != null) {
      setState(() => _usernameError = usernameCheck.errorMessage);
      return;
    }

    final hasAuthSession = ref.read(authControllerProvider).value?.user != null;
    if (hasAuthSession) {
      setState(() => _isSaving = true);
      final result = await ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            username: username,
            bio: _bioController.text,
            dailyGoal: _dailyGoal,
          );
      if (!mounted) return;
      setState(() => _isSaving = false);

      if (result case Failure(error: final err)) {
        if (err is ValidationException) {
          final fieldErr = err.firstErrorFor('username');
          if (fieldErr != null) {
            setState(() => _usernameError = fieldErr);
            return;
          }
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err.message)),
        );
        return;
      }
    }

    final notifier = ref.read(profileSetupProvider.notifier);
    notifier.setUsername(username);
    notifier.setBio(_bioController.text);
    notifier.setDailyStepGoal(_dailyGoal);
    if (_avatarBytes != null) {
      notifier.setAvatarBytes(_avatarBytes);
    }

    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated!')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final formattedGoal = NumberFormat.decimalPattern().format(_dailyGoal);
    final authUser = ref.watch(authControllerProvider).value?.user;
    final usernameCheck = ref.watch(usernameCheckControllerProvider);
    final effectiveUsernameError = _usernameError ??
        (usernameCheck.isUnavailable ? usernameCheck.errorMessage : null);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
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
                  Center(
                    child: AvatarView(
                      size: 104,
                      imageBytes: _avatarBytes,
                      imageUrl: authUser?.avatarUrl,
                      username: _usernameController.text,
                      heroTag: null,
                      showEditBadge: true,
                      onTap: _pickAvatar,
                    ),
                  ),
                  if (_avatarUploadProgress != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Center(
                      child: SizedBox(
                        width: 140,
                        child: ProgressBar(progress: _avatarUploadProgress!),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _usernameController,
                    label: 'Username',
                    hint: 'sunny_walker',
                    errorText: effectiveUsernameError,
                    onChanged: (value) {
                      if (_usernameError != null) {
                        setState(() => _usernameError = null);
                      } else {
                        setState(() {});
                      }
                      final currentUser =
                          ref.read(authControllerProvider).value?.user;
                      if (currentUser != null) {
                        ref
                            .read(usernameCheckControllerProvider.notifier)
                            .onUsernameChanged(
                              value,
                              ignoreCurrentUsername: currentUser.username,
                            );
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _bioController,
                    label: 'Bio',
                    hint: 'What keeps you moving?',
                    maxLines: 3,
                    minLines: 2,
                    maxLength: 140,
                  ),
                  const SizedBox(height: AppSpacing.lg),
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
                                  'Daily step goal',
                                  style: textTheme.titleMedium,
                                ),
                              ),
                              Text(
                                '$formattedGoal steps',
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
                          Slider(
                            value: _dailyGoal.toDouble(),
                            min: 2000,
                            max: 20000,
                            divisions: 36,
                            onChanged: (value) {
                              final rounded = (value / 500).round() * 500;
                              if (rounded != _dailyGoal) {
                                HapticFeedback.selectionClick();
                                setState(() => _dailyGoal = rounded);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Save Changes',
                    isLoading: _isSaving,
                    onPressed: _isSaving ? null : _save,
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
