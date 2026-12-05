import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:six_on_six/app/logger.dart';
import 'package:six_on_six/app/providers.dart';
import 'package:six_on_six/app/theme.dart';
import 'package:six_on_six/core/domain/motivation.dart';
import 'package:six_on_six/core/domain/user_state.dart';
import 'package:six_on_six/core/ui/ace.dart';
import 'package:six_on_six/core/ui/dialogs.dart';
import 'package:six_on_six/core/ui/tap_haptics.dart';
import 'package:six_on_six/features/goal/presentation/reminder_tiles.dart';

/// App version shown under About. Keep in step with pubspec.yaml.
const appVersion = '0.2.0';

const _logger = AppLogger('settings');

/// Settings: appearance, sound, haptics, goal and reminders, about, the
/// developer menu, and reset progress.
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final goal = ref.watch(motivationProvider.select((m) => m.goal));
    final text = Theme.of(context).textTheme;
    final tokens = AppTokens.of(context);

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Semantics(
        header: true,
        child: Text(
          title.toUpperCase(),
          style: text.labelLarge?.copyWith(color: tokens.textSecondary),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          section('Appearance'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemePreference>(
              segments: const [
                ButtonSegment(
                  value: ThemePreference.system,
                  label: Text('System'),
                ),
                ButtonSegment(
                  value: ThemePreference.light,
                  label: Text('Light'),
                ),
                ButtonSegment(value: ThemePreference.dark, label: Text('Dark')),
              ],
              selected: {settings.theme},
              onSelectionChanged: (value) =>
                  controller.update(settings.copyWith(theme: value.first)),
            ),
          ),
          section('Feedback'),
          SwitchListTile(
            title: const Text('Sound effects'),
            subtitle: const Text('Follows the silent switch'),
            value: settings.soundOn,
            onChanged: (on) {
              TapHaptics.play();
              controller.update(settings.copyWith(soundOn: on));
            },
          ),
          SwitchListTile(
            title: const Text('Haptics'),
            value: settings.hapticsOn,
            onChanged: (on) {
              // Turning haptics on gives a tap, so it's clear it worked.
              TapHaptics.enabled = on;
              TapHaptics.play();
              controller.update(settings.copyWith(hapticsOn: on));
            },
          ),
          section('Progress'),
          ListTile(
            leading: const Icon(Icons.flag_rounded),
            title: const Text('Daily goal'),
            subtitle: Text('${goal.label}: ${goal.minutes} min a day'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => unawaited(context.push('/goal')),
          ),
          const ReminderTiles(),
          ListTile(
            key: const ValueKey('replay-tips'),
            leading: const Icon(Icons.tips_and_updates_rounded),
            title: const Text('Replay the tutorial'),
            subtitle: const Text("Ace's tips show again on each screen"),
            onTap: () {
              ref.read(settingsProvider.notifier).replayTips();
              context.go('/learn');
            },
          ),
          section('About'),
          const ListTile(
            title: Text('6 On Six'),
            subtitle: Text(
              'Version $appVersion\n'
              'Yash Dubey and Issey Wu\n'
              'PROCTECH 4TR3 Capstone, McMaster University',
            ),
            isThreeLine: true,
          ),
          ListTile(
            key: const ValueKey('developer-menu'),
            leading: const Icon(Icons.build_rounded),
            title: const Text('Developer menu'),
            subtitle: const Text('Demo and testing tools'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => unawaited(context.push('/profile/settings/developer')),
          ),
          // Risky, so it sits last, on its own, in red.
          const Divider(height: 32),
          ListTile(
            key: const ValueKey('reset-progress'),
            leading: Icon(Icons.delete_forever_rounded, color: tokens.error),
            title: Text(
              'Reset progress',
              style: TextStyle(
                color: tokens.error,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: const Text('Start over as a new learner'),
            onTap: () async {
              final confirmed = await confirmSheet(
                context,
                title: 'Reset progress?',
                message:
                    'This clears everything, including your XP, streak, '
                    'lessons, quests, league and avatar, and takes you back '
                    "to the welcome screen. This can't be undone.",
                stay: 'Keep my progress',
                action: 'Reset progress',
                art: const Ace(
                  height: 110,
                  action: AceAction.sad,
                  mood: AceMood.sad,
                  semanticLabel: 'Ace the eagle, looking sad',
                ),
              );
              if (confirmed && context.mounted) {
                await _startOver(context, ref);
              }
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Resets the learner after the confirm sheet. Goes to the welcome screen
/// only once everything has been cleared and saved. If saving fails,
/// nothing changes and a message offers to try again.
Future<void> _startOver(BuildContext context, WidgetRef ref) async {
  try {
    await startOver(ref);
  } on Object catch (error, stack) {
    _logger.error('Could not reset progress', error: error, stackTrace: stack);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          key: const ValueKey('reset-failed'),
          content: const Text(
            "Couldn't reset your progress. Nothing was changed.",
          ),
          action: SnackBarAction(
            label: 'Try again',
            onPressed: () => unawaited(_startOver(context, ref)),
          ),
        ),
      );
    return;
  }
  if (context.mounted) context.go('/welcome');
}
