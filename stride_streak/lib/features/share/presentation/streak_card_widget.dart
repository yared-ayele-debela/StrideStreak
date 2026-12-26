import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum StreakCardFormat { story, square }

enum StreakCardTheme { green, orange, dark }

class StreakCardWidget extends StatelessWidget {
  const StreakCardWidget({
    super.key,
    required this.format,
    required this.theme,
    required this.username,
    required this.currentStreak,
    required this.weeklySteps,
  });

  final StreakCardFormat format;
  final StreakCardTheme theme;
  final String username;
  final int currentStreak;
  final int weeklySteps;

  @override
  Widget build(BuildContext context) {
    final colors = switch (theme) {
      StreakCardTheme.green => (
        const Color(0xFF22A66F),
        const Color(0xFF0D5C40),
      ),
      StreakCardTheme.orange => (
        const Color(0xFFFF9F43),
        const Color(0xFFC95D20),
      ),
      StreakCardTheme.dark => (
        const Color(0xFF202A35),
        const Color(0xFF090D12),
      ),
    };
    final size = format == StreakCardFormat.story
        ? const Size(1080, 1920)
        : const Size(1080, 1080);

    return SizedBox(
      width: size.width,
      height: size.height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.$1, colors.$2],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -180,
              top: size.height * .12,
              child: Container(
                width: 600,
                height: 600,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: .07),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                90,
                format == StreakCardFormat.story ? 150 : 80,
                90,
                format == StreakCardFormat.story ? 90 : 50,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .7),
                            width: 8,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          username.isEmpty
                              ? 'S'
                              : username.substring(0, 1).toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF22A66F),
                            fontSize: 70,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 35),
                      Expanded(
                        child: Text(
                          '@${username.isEmpty ? 'strider' : username}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 52,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: Color(0xFFFFA726),
                    size: format == StreakCardFormat.story ? 190 : 130,
                  ),
                  SizedBox(height: format == StreakCardFormat.story ? 25 : 12),
                  Text(
                    '$currentStreak',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: format == StreakCardFormat.story ? 230 : 150,
                      height: .9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    'DAY STREAK',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: format == StreakCardFormat.story ? 78 : 58,
                      letterSpacing: 5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  SizedBox(height: format == StreakCardFormat.story ? 120 : 35),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      vertical: 45,
                      horizontal: 50,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(55),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .25),
                        width: 3,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.directions_walk_rounded,
                          color: Colors.white,
                          size: 72,
                        ),
                        const SizedBox(width: 30),
                        Expanded(
                          child: Text(
                            '${NumberFormat.decimalPattern().format(weeklySteps)} steps this week',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 46,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.directions_walk_rounded,
                          color: Color(0xFF22A66F),
                          size: 48,
                        ),
                      ),
                      const SizedBox(width: 24),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'StrideStreak',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 44,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Every step counts',
                            style: TextStyle(color: Colors.white, fontSize: 32),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
