import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:six_on_six/app/app.dart';
import 'package:six_on_six/app/providers.dart';
import 'package:six_on_six/core/data/in_memory_progress_repository.dart';
import 'package:six_on_six/core/domain/content_repository.dart';
import 'package:six_on_six/core/domain/course.dart';
import 'package:six_on_six/core/domain/tips.dart';
import 'package:six_on_six/core/domain/user_state.dart';
import 'package:six_on_six/features/learning_path/presentation/coming_soon.dart';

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
          title: 'Only lesson',
          cards: [TeachingCard(title: 'Card', body: 'Body')],
          questions: [
            Question(
              id: 'q1',
              type: QuestionType.trueFalse,
              prompt: 'A question.',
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

Future<ProviderContainer> _pump(WidgetTester tester) async {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  const state = StoredState(
    settings: AppSettings(welcomeSeen: true, tipsSeen: Tips.all),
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
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('the course button lists the courses coming soon', (
    tester,
  ) async {
    final container = await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('courses')));
    await tester.pumpAndSettle();
    expect(find.text('Your courses'), findsOneWidget);
    expect(find.text('Indoor volleyball'), findsOneWidget);
    expect(find.text('SOON'), findsNWidgets(2));
    // Opening the list clears the "new" dot.
    expect(container.read(settingsProvider).tipsSeen, contains(coursesSeenId));

    await tester.tap(find.byKey(const ValueKey('course-Beach volleyball')));
    await tester.pumpAndSettle();
    expect(find.text('Beach volleyball is coming to 6 On Six'), findsOneWidget);
    expect(find.text('COMING SOON'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('Beach volleyball is coming to 6 On Six'), findsNothing);
  });

  testWidgets('unit 5 sits at the end of the path with a sneak peek', (
    tester,
  ) async {
    await _pump(tester);
    final unit5 = find.byKey(const ValueKey('unit-5'));
    await tester.scrollUntilVisible(unit5, 200);
    await tester.pumpAndSettle();
    expect(find.text('You make the call'), findsOneWidget);

    await tester.tap(unit5);
    await tester.pumpAndSettle();
    expect(find.text('SNEAK PEEK'), findsOneWidget);
    await tester.ensureVisible(find.text('Got it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text('SNEAK PEEK'), findsNothing);
  });
}
