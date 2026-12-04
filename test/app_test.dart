import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:six_on_six/app/app.dart';
import 'package:six_on_six/app/providers.dart';
import 'package:six_on_six/core/data/in_memory_progress_repository.dart';
import 'package:six_on_six/core/domain/tips.dart';
import 'package:six_on_six/core/domain/user_state.dart';
import 'package:six_on_six/features/learning_path/presentation/home_screen.dart';
import 'package:six_on_six/features/welcome/presentation/welcome_screen.dart';

Future<void> pumpApp(WidgetTester tester, StoredState state) async {
  // Turns off the looping pulse on the current node so the test can settle.
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        initialStateProvider.overrideWithValue(state),
        progressRepositoryProvider.overrideWithValue(
          InMemoryProgressRepository(state),
        ),
      ],
      child: const SixOnSixApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first launch shows the welcome screen, then Lesson 1.1', (
    tester,
  ) async {
    await pumpApp(tester, const StoredState());
    expect(find.byType(WelcomeScreen), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to the court'), findsOneWidget);
  });

  testWidgets('a returning player can skip the tutorial after confirming', (
    tester,
  ) async {
    await pumpApp(tester, const StoredState());
    await tester.tap(find.byKey(const ValueKey('skip-tutorial')));
    await tester.pumpAndSettle();
    expect(find.text('Skip the tutorial?'), findsOneWidget);
    await tester.tap(find.text('Skip tutorial'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('tips-ok')), findsNothing);
  });

  testWidgets('a returning learner opens on the learning path', (tester) async {
    await pumpApp(
      tester,
      const StoredState(
        settings: AppSettings(welcomeSeen: true, tipsSeen: Tips.all),
      ),
    );
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Court, positions and roles'), findsOneWidget);
    expect(find.text('Learn'), findsOneWidget);
    expect(find.text('Glossary'), findsOneWidget);
    // The profile opens from the picture at the top, not from a tab.
    expect(find.text('Profile'), findsNothing);
    expect(find.byKey(const ValueKey('profile-button')), findsOneWidget);
  });

  testWidgets('glossary search filters terms and shows a no-match message', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const StoredState(
        settings: AppSettings(welcomeSeen: true, tipsSeen: Tips.all),
      ),
    );
    await tester.tap(find.text('Glossary'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'libero');
    await tester.pumpAndSettle();
    expect(find.text('Libero'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'zzzz');
    await tester.pumpAndSettle();
    expect(find.textContaining('No terms match'), findsOneWidget);
  });
}
