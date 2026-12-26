import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/theme.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/challenge_models.dart';
import '../providers/challenges_controller.dart';

/// Create Challenge screen with name field, 3/7/14-day duration chips,
/// searchable friend picker with selected chips, and a Start button.
class CreateChallengeScreen extends ConsumerStatefulWidget {
  const CreateChallengeScreen({super.key});

  @override
  ConsumerState<CreateChallengeScreen> createState() =>
      _CreateChallengeScreenState();
}

class _CreateChallengeScreenState extends ConsumerState<CreateChallengeScreen> {
  static const List<int> _durations = [3, 7, 14];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  int _durationDays = 7;
  final List<ChallengeParticipant> _selectedFriends = [
    ChallengesController.selectableFriends.first,
  ];
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggleFriend(ChallengeParticipant friend) {
    HapticFeedback.selectionClick();
    setState(() {
      final exists = _selectedFriends.any((f) => f.id == friend.id);
      if (exists) {
        _selectedFriends.removeWhere((f) => f.id == friend.id);
      } else {
        _selectedFriends.add(friend);
      }
    });
  }

  void _handleStart() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give your challenge a fun name');
      return;
    }
    if (_selectedFriends.isEmpty) {
      setState(() => _error = 'Pick at least one friend to challenge');
      return;
    }

    HapticFeedback.mediumImpact();
    final created = ref
        .read(challengesControllerProvider.notifier)
        .createChallenge(
          name: name,
          durationDays: _durationDays,
          friends: _selectedFriends,
        );
    context.pushReplacement(AppRoutes.challengeDetailPath(created.id));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final query = _searchController.text.trim().toLowerCase();
    final filteredFriends = ChallengesController.selectableFriends
        .where((f) => query.isEmpty || f.name.toLowerCase().contains(query))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Create Challenge')),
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
                  AppTextField(
                    controller: _nameController,
                    label: 'Challenge name',
                    hint: 'e.g. Weekend 25K Sprint',
                    errorText: _error,
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Duration', style: textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    children: _durations.map((days) {
                      final selected = _durationDays == days;
                      return ChoiceChip(
                        label: Text('$days days'),
                        selected: selected,
                        selectedColor: colors.primary.withValues(alpha: 0.16),
                        side: BorderSide(
                          color: selected ? colors.primary : colors.border,
                          width: AppSizes.borderWidth,
                        ),
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: selected ? colors.primary : colors.textPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          setState(() => _durationDays = days);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  AppTextField(
                    controller: _searchController,
                    label: 'Invite friends',
                    hint: 'Search friends by name...',
                    prefixIcon: Icons.search_rounded,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_selectedFriends.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: _selectedFriends.map((friend) {
                        return InputChip(
                          label: Text(friend.name),
                          avatar: CircleAvatar(
                            backgroundColor: colors.primary.withValues(
                              alpha: 0.2,
                            ),
                            child: Text(
                              friend.initial,
                              style: TextStyle(
                                color: colors.primary,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          onDeleted: () => _toggleFriend(friend),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Card(
                    child: Column(
                      children: filteredFriends.map((friend) {
                        final selected = _selectedFriends.any(
                          (f) => f.id == friend.id,
                        );
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: colors.skyBlue.withValues(
                              alpha: 0.16,
                            ),
                            child: Text(
                              friend.initial,
                              style: TextStyle(
                                color: colors.skyBlue,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          title: Text(friend.name, style: textTheme.titleMedium),
                          trailing: Checkbox(
                            value: selected,
                            activeColor: colors.primary,
                            onChanged: (_) => _toggleFriend(friend),
                          ),
                          onTap: () => _toggleFriend(friend),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Start Challenge',
                    icon: Icon(
                      Icons.flag_rounded,
                      color: colors.onBrand,
                      size: AppSizes.iconSm,
                    ),
                    onPressed: _handleStart,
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
