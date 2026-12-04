import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:six_on_six/app/app.dart';
import 'package:six_on_six/app/providers.dart';
import 'package:six_on_six/app/router.dart';
import 'package:six_on_six/core/data/in_memory_progress_repository.dart';
import 'package:six_on_six/core/domain/content_repository.dart';
import 'package:six_on_six/core/domain/course.dart';
import 'package:six_on_six/core/domain/progress.dart';
import 'package:six_on_six/core/domain/tips.dart';
import 'package:six_on_six/core/domain/user_state.dart';

const _course = Course(
  schemaVersion: 2,
  units: [
    Unit(
      id: 'u1',
      title: 'Unit one',
      description: 'd',
      lessons: [
        Lesson(
          id: 'u1.l1',
          title: 'Two cards',
          cards: [
            TeachingCard(title: 'First card', body: 'One', check: ['q1']),
            TeachingCard(title: 'Second card', body: 'Two', check: ['q2']),
          ],
          questions: [
            Question(
              id: 'q1',
              type: QuestionType.trueFalse,
              prompt: 'First question.',
              explanation: 'Yes.',
              answer: 'true',
            ),
            Question(
              id: 'q2',
              type: QuestionType.trueFalse,
              prompt: 'Second question.',
              explanation: 'Yes.',
              answer: 'true',
            ),
          ],
        ),
      ],
    ),
  ],
);

class _FakeContent implements ContentRepository {
  @override
  Future<Course> loadCourse() async => _course;
}

/// Lets everything finish. With animations on, some (like Ace) never stop,
/// so it pumps for a fixed time instead of waiting for them to settle.
Future<void> _settle(WidgetTester tester, {required bool animations}) async {
  if (!animations) {
    await tester.pumpAndSettle();
    return;
  }
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _pump(WidgetTester tester, {bool animations = false}) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: !animations);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  // A replay: the lesson is already done, so the skip button shows.
  const state = StoredState(
    settings: AppSettings(welcomeSeen: true, tipsSeen: Tips.all),
    progress: Progress(completed: {'u1.l1'}, xp: 10),
  );
  final container = ProviderContainer(
    overrides: [
      initialStateProvider.overrideWithValue(state),
      progressRepositoryProvider.overrideWithValue(
        InMemoryProgressRepository(state),
      ),
      contentRepositoryProvider.overrideWithValue(_FakeContent()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const SixOnSixApp()),
  );
  await _settle(tester, animations: animations);
  container.read(routerProvider).go('/lesson/u1.l1');
  await _settle(tester, animations: animations);
}

void main() {
  testWidgets('skipping turns off every card, and the book brings them back', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('First card'), findsOneWidget);
    expect(find.text('Skip all 2 teaching cards'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('skip-cards')));
    await tester.pumpAndSettle();
    expect(find.text('First question.'), findsOneWidget);
    expect(find.textContaining('Teaching cards are off'), findsOneWidget);

    // The book in the top bar turns them back on, starting with the card
    // for the question on screen.
    await tester.tap(find.byKey(const ValueKey('cards-on')));
    await tester.pumpAndSettle();
    expect(find.text('First card'), findsOneWidget);
    expect(find.byKey(const ValueKey('cards-on')), findsNothing);
  });

  testWidgets('turning cards on and skipping again mid-transition is safe', (
    tester,
  ) async {
    await _pump(tester, animations: true);
    await tester.tap(find.byKey(const ValueKey('skip-cards')));
    await _settle(tester, animations: true);

    // Back to the cards, then skip again before the old question has
    // finished fading out. AnimatedSwitcher drops an outgoing child that
    // shares the new child's key, so the two question screens never use
    // the same global keys at once.
    await tester.tap(find.byKey(const ValueKey('cards-on')));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.byKey(const ValueKey('skip-cards')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.takeException(), isNull);

    await _settle(tester, animations: true);
    expect(find.text('First question.'), findsOneWidget);
  });
}
