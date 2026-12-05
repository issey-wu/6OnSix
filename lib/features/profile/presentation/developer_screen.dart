import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:six_on_six/app/providers.dart';
import 'package:six_on_six/core/domain/league.dart';
import 'package:six_on_six/core/domain/motivation.dart';
import 'package:six_on_six/features/goal/presentation/reminder_tiles.dart';
import 'package:six_on_six/features/profile/presentation/jump_sheet.dart';

/// Developer menu, opened from Settings: tools for demos and testing, such as
/// moving the app's date, jumping to any lesson and sending a test reminder.
/// Shown in every build, release included, because the app is only used for
/// demos.
class DeveloperScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shift = ref.watch(clockShiftProvider);
    final shiftController = ref.read(clockShiftProvider.notifier);
    final now = ref.watch(clockProvider).now().toLocal();
    final progress = ref.watch(progressProvider);
    final days = shift.inDays;
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${now.year}-${two(now.month)}-${two(now.day)}';

    return Scaffold(
      appBar: AppBar(title: const Text('Developer menu')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.skip_next_rounded),
            title: const Text('Jump to any lesson'),
            onTap: () => unawaited(_jump(context, ref)),
          ),
          ListTile(
            key: const ValueKey('test-reminder'),
            leading: const Icon(Icons.notifications_rounded),
            title: const Text('Send a test reminder'),
            subtitle: const Text('Arrives in about 5 seconds'),
            onTap: () => unawaited(sendTestReminder(context, ref)),
          ),
          const Divider(height: 24),
          ListTile(
            leading: const Icon(Icons.event_rounded),
            title: const Text('App date'),
            subtitle: Text(
              '$date${days == 0 ? '' : ' (+$days days)'} · '
              'streak ${progress.streakOn(now)}',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.today_rounded),
            title: const Text('Simulate next day'),
            onTap: () {
              shiftController.addDays(1);
              // As if the app had just been opened on the new day.
              ref.read(progressProvider.notifier).checkStreakFreezes();
              ref.read(leagueProvider.notifier).settle();
            },
          ),
          ListTile(
            leading: const Icon(Icons.update_rounded),
            title: const Text('Reset clock to today'),
            onTap: shiftController.reset,
          ),
          _FreezeTile(freezes: ref.watch(motivationProvider).freezes),
          ListTile(
            key: const ValueKey('end-league-week'),
            leading: const Icon(Icons.leaderboard_rounded),
            title: const Text('End this league week now'),
            subtitle: Text(_leagueStatus(ref.watch(leagueProvider))),
            onTap: () {
              ref.read(leagueProvider.notifier).endWeekNow();
              context.go('/league');
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Future<void> _jump(BuildContext context, WidgetRef ref) async {
    final course = ref.read(courseProvider).value;
    if (course == null) return;
    final router = GoRouter.of(context);
    final nodeId = await showJumpSheet(
      context,
      course: course,
      progress: ref.read(progressProvider),
    );
    if (nodeId != null) unawaited(router.push('/lesson/$nodeId'));
  }
}

/// Streak freezes held, with buttons to take one back or give one more.
class _FreezeTile extends ConsumerWidget {
  const new({required this.freezes});

  final int freezes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(motivationProvider.notifier);
    return ListTile(
      leading: const Icon(Icons.ac_unit_rounded),
      title: const Text('Streak freezes'),
      subtitle: Text('Holding $freezes of $maxStreakFreezes'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.outlined(
            key: const ValueKey('take-freeze'),
            tooltip: 'Take a streak freeze back',
            onPressed: freezes > 0 ? controller.takeFreeze : null,
            icon: const Icon(Icons.remove_rounded),
          ),
          const SizedBox(width: 4),
          IconButton.outlined(
            key: const ValueKey('give-freeze'),
            tooltip: 'Give a streak freeze',
            onPressed: freezes < maxStreakFreezes
                ? controller.giveFreeze
                : null,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

String _leagueStatus(LeagueState league) => league.joined
    ? '${league.division.label}, ${league.xp} XP this week'
    : '${league.division.label}, not joined this week';
