import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:six_on_six/app/providers.dart';
import 'package:six_on_six/app/theme.dart';
import 'package:six_on_six/core/domain/course.dart';
import 'package:six_on_six/core/ui/ace.dart';
import 'package:six_on_six/core/ui/components.dart';

// Teasers for what is coming next: two new courses, opened from the course
// button at the top left of the Learn tab (where Duolingo keeps its course
// flag), and a fifth unit shown at the end of the path. Nothing here can be
// started yet; each screen says "Coming soon".

/// Marks the course button as opened, so its "new" dot goes away. Kept with
/// the first-run tips, as it is the same kind of one-time hint.
const coursesSeenId = 'home.courses';

/// A course that is on the way.
class _Upcoming {
  const new({
    required this.title,
    required this.short,
    required this.heading,
    required this.intro,
    required this.icon,
    required this.tint,
    required this.ink,
    required this.facts,
    required this.court,
  });

  final String title;
  final String short;
  final String heading;
  final String intro;
  final IconData icon;

  /// The badge and label background, and the teaser's top panel.
  final Color tint;

  /// Icons and label text on [tint].
  final Color ink;
  final List<(IconData, String)> facts;
  final Widget court;
}

const _beach = _Upcoming(
  title: 'Beach volleyball',
  short: '2 v 2 on sand. Fewer players, more ground to cover.',
  heading: 'Beach volleyball is coming to 6 On Six',
  intro:
      'A new course for the sand game. Same short lessons, new rules '
      'to learn.',
  icon: Icons.beach_access_rounded,
  tint: Color(0xFFF4D9A6),
  ink: Color(0xFF6B4510),
  facts: [
    (Icons.group_rounded, 'Two players a side, and no substitutes'),
    (Icons.straighten_rounded, 'A smaller court: 16 m by 8 m'),
    (Icons.front_hand_rounded, 'A block counts as one of your three touches'),
  ],
  court: _Court.beach(),
);

const _nineMan = _Upcoming(
  title: '9-man volleyball',
  short: '9 v 9 on a bigger court, with no rotations.',
  heading: '9-man volleyball is coming to 6 On Six',
  intro:
      'A game that grew up in Chinatowns across North America, '
      "Toronto's included.",
  icon: Icons.diversity_3_rounded,
  tint: Color(0xFFDDE4FA),
  ink: Color(0xFF3554B0),
  facts: [
    (
      Icons.groups_rounded,
      'Nine players a side, often five at the net and four behind',
    ),
    (
      Icons.sync_disabled_rounded,
      'No rotations, so players keep to the spots they know best',
    ),
    (
      Icons.straighten_rounded,
      'A slightly bigger court, about 10 m by '
          '20 m',
    ),
  ],
  court: _Court.nineMan(),
);

/// The course button for the Learn tab's top bar. Opens the course list.
class CourseButton extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = AppTokens.of(context);
    final isNew = ref.watch(
      settingsProvider.select((s) => !s.tipsSeen.contains(coursesSeenId)),
    );
    void open() {
      ref.read(settingsProvider.notifier).tipSeen(coursesSeenId);
      unawaited(showCourses(context));
    }

    return Semantics(
      button: true,
      label: isNew
          ? 'Courses: indoor volleyball. New courses coming soon'
          : 'Courses: indoor volleyball',
      onTap: open,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('courses'),
        behavior: HitTestBehavior.opaque,
        onTap: open,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tokens.brandRed,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.sports_volleyball_rounded,
                    size: 21,
                    color: tokens.brandYellow,
                  ),
                ),
                if (isNew)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: tokens.brandOrange,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The course list: the current course, then the ones coming soon.
Future<void> showCourses(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheetContext) => _CourseList(
    onOpen: (course) {
      Navigator.pop(sheetContext);
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => _TeaserScreen(course: course),
        ),
      );
    },
  ),
);

class _CourseList extends ConsumerWidget {
  const new({required this.onOpen});

  final ValueChanged<_Upcoming> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final course = ref.watch(courseProvider).value;
    final done = ref.watch(progressProvider).completed;
    final lessons = [
      for (final Unit unit in course?.units ?? const <Unit>[]) ...unit.lessons,
    ];
    final finished = lessons.where((l) => done.contains(l.id)).length;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Your courses',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 12),
            _CourseTile(
              title: 'Indoor volleyball',
              subtitle: '6 v 6 · $finished of ${lessons.length} lessons',
              icon: Icons.sports_volleyball_rounded,
              tint: tokens.brandRed,
              ink: tokens.brandYellow,
              selected: true,
              trailing: Icon(
                Icons.check_circle_rounded,
                color: tokens.brandOrange,
              ),
              onTap: () => Navigator.pop(context),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'COMING SOON',
                  style: text.labelLarge?.copyWith(
                    color: tokens.textSecondary,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Divider(color: tokens.surfaceMuted, thickness: 2),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (final course in const [_beach, _nineMan]) ...[
              _CourseTile(
                key: ValueKey('course-${course.title}'),
                title: course.title,
                subtitle: course.short,
                icon: course.icon,
                tint: course.tint,
                ink: course.ink,
                trailing: const _SoonLabel(),
                onTap: () => onOpen(course),
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            Text(
              'Your streak, XP and league will carry over to every course.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: tokens.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.ink,
    required this.trailing,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final Color ink;
  final Widget trailing;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: selected ? tokens.selectedBg : Theme.of(context).cardColor,
      shape: LedgeBorder(
        side: BorderSide(
          color: selected ? tokens.brandOrange : tokens.surfaceMuted,
          width: 2,
        ),
      ),
      child: InkWell(
        customBorder: const LedgeBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 28, color: ink),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// "SOON", in the brand maroon like every "coming soon" label.
class _SoonLabel extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) =>
      _ComingSoonChip(color: AppTokens.of(context).brandRed, text: 'SOON');
}

/// A full-screen teaser for one course.
class _TeaserScreen extends StatelessWidget {
  const new({required this.course});

  final _Upcoming course;

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: Column(
        children: [
          // The header scrolls with the facts, so the Got it button stays
          // on screen even on a short viewport, such as landscape.
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                ColoredBox(
                  color: course.tint,
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 300,
                      child: Stack(
                        children: [
                          Positioned(
                            top: 4,
                            left: 4,
                            child: IconButton(
                              tooltip: 'Close',
                              icon: const Icon(Icons.close_rounded),
                              color: course.ink,
                              onPressed: () => Navigator.pop(context),
                            ),
                          ),
                          Positioned(
                            top: 16,
                            right: 16,
                            child: _ComingSoonChip(color: tokens.brandRed),
                          ),
                          Align(
                            alignment: const Alignment(-0.45, 0.25),
                            child: course.court,
                          ),
                          const Positioned(
                            right: 8,
                            bottom: -20,
                            child: Ace(height: 170, action: AceAction.cheer),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          course.heading,
                          style: text.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        course.intro,
                        style: text.bodyLarge?.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final (icon, fact) in course.facts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: course.tint,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(icon, size: 24, color: course.ink),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  fact,
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A whole court seen from above, the net across the middle: the other
/// team (light shade) at the top and your team (dark shade) at the bottom.
/// Player spots are centres, in logical pixels from the court's top left.
class _Court extends StatelessWidget {
  const new({
    required this.width,
    required this.height,
    required this.dot,
    required this.surface,
    required this.net,
    required this.theirColor,
    required this.yourColor,
    required this.theirs,
    required this.yours,
  });

  /// Beach: two a side.
  const new beach()
    : this(
        width: 120,
        height: 200,
        dot: 24,
        surface: const Color(0xFFE9C98C),
        net: const Color(0xFF6B4510),
        theirColor: const Color(0xFFFFE3B0),
        yourColor: const Color(0xFF6B4510),
        theirs: const [Offset(36, 50), Offset(84, 50)],
        yours: const [Offset(36, 150), Offset(84, 150)],
      );

  /// 9-man: five at the net on each side. The other team's back four stand
  /// in a diamond, yours in a square.
  const new nineMan()
    : this(
        width: 156,
        height: 260,
        dot: 18,
        surface: const Color(0xFF8E9196),
        net: const Color(0xFF1C2B5E),
        theirColor: const Color(0xFFC9D4F7),
        yourColor: const Color(0xFF2A438F),
        theirs: const [
          Offset(78, 22),
          Offset(40, 52),
          Offset(116, 52),
          Offset(78, 82),
          Offset(18, 112),
          Offset(48, 112),
          Offset(78, 112),
          Offset(108, 112),
          Offset(138, 112),
        ],
        yours: const [
          Offset(18, 148),
          Offset(48, 148),
          Offset(78, 148),
          Offset(108, 148),
          Offset(138, 148),
          Offset(46, 192),
          Offset(110, 192),
          Offset(46, 234),
          Offset(110, 234),
        ],
      );

  final double width;
  final double height;
  final double dot;

  /// Sand for beach, street asphalt for 9-man.
  final Color surface;
  final Color net;

  /// The other team is the light shade, your team the dark one.
  final Color theirColor;
  final Color yourColor;
  final List<Offset> theirs;
  final List<Offset> yours;

  @override
  Widget build(BuildContext context) {
    Widget player(Offset at, Color color) => Positioned(
      left: at.dx - dot / 2,
      top: at.dy - dot / 2,
      child: Container(
        width: dot,
        height: dot,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
        ),
      ),
    );
    return Semantics(
      image: true,
      label:
          'A court from above with ${yours.length} players on each side '
          'of the net',
      child: SizedBox(
        width: width + 8,
        height: height + 8,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  border: Border.all(color: Colors.white, width: 4),
                ),
              ),
            ),
            // The net, sticking out a little past each side line.
            Positioned(
              left: -6,
              right: -6,
              top: 4 + height / 2 - 2.5,
              height: 5,
              child: ColoredBox(color: net),
            ),
            Positioned(
              left: 4,
              top: 4,
              width: width,
              height: height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final at in theirs) player(at, theirColor),
                  for (final at in yours) player(at, yourColor),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unit 5, at the end of the path: a header and two locked lessons. Tapping
/// either opens a sneak peek.
class ComingSoonUnit extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    void open() => unawaited(_showUnitPeek(context));
    Widget lesson(String label, double offset) => Align(
      alignment: Alignment(offset, 0),
      child: Semantics(
        button: true,
        label: '$label, coming soon',
        onTap: open,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Container(
                  width: 60,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: tokens.surfaceMuted, width: 3),
                  ),
                  child: Icon(Icons.lock_rounded, color: tokens.textSecondary),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: text.labelLarge?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      children: [
        const SizedBox(height: 16),
        Material(
          color: tokens.brandRed.withValues(alpha: 0.07),
          shape: LedgeBorder(
            side: BorderSide(
              color: tokens.brandRed.withValues(alpha: 0.35),
              width: 2,
            ),
          ),
          child: InkWell(
            key: const ValueKey('unit-5'),
            customBorder: const LedgeBorder(),
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'UNIT 5',
                              style: text.labelLarge?.copyWith(
                                color: tokens.brandOrange,
                                letterSpacing: 1.2,
                              ),
                            ),
                            _ComingSoonChip(color: tokens.brandRed),
                          ],
                        ),
                        Text(
                          'You make the call',
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Rule on real rallies: legal or not, and who gets '
                          'the point.',
                          style: text.bodyMedium?.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  const _Unit5Badge(),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        lesson('Legal or not?', -0.45),
        lesson('Whose point?', 0),
      ],
    );
  }
}

class _ComingSoonChip extends StatelessWidget {
  const new({required this.color, this.text = 'COMING SOON'});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        color: Colors.white,
        letterSpacing: 0.5,
      ),
    ),
  );
}

/// Unit 5's badge: the referee's raised hand, in the unit badge style.
class _Unit5Badge extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: tokens.brandYellow,
        shape: BoxShape.circle,
        border: Border.all(color: tokens.brandRed, width: 3),
      ),
      child: Icon(unitSymbol(5), size: 32, color: tokens.brandRed),
    );
  }
}

Future<void> _showUnitPeek(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (sheetContext) => const _UnitPeek(),
);

class _UnitPeek extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    Widget lesson(String title, String detail) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border.all(color: tokens.surfaceMuted, width: 2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.lock_rounded, color: tokens.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  detail,
                  style: text.bodySmall?.copyWith(color: tokens.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const _Unit5Badge(),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UNIT 5 · COMING SOON',
                        style: text.labelLarge?.copyWith(
                          color: tokens.brandOrange,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Semantics(
                        header: true,
                        child: Text(
                          'You make the call',
                          style: text.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              "Put the rules you've learned to work. Read a rally, spot what "
              'went wrong and decide who gets the point.',
              style: text.bodyLarge?.copyWith(color: tokens.textSecondary),
            ),
            const SizedBox(height: 14),
            lesson('Legal or not?', 'Spot an overlap or a lineup out of order'),
            lesson('Whose point?', 'Read a rally and award the point'),
            lesson("Ref's view", 'Mixed calls, from serve to block'),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tokens.selectedBg,
                border: Border.all(
                  color: tokens.brandOrange.withValues(alpha: 0.4),
                  width: 2,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.visibility_rounded,
                        size: 18,
                        color: tokens.brandOrange,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'SNEAK PEEK',
                        style: text.labelMedium?.copyWith(
                          color: tokens.brandOrange,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your team attacks. A blocker on the other team gets a '
                    'fingertip on the ball, and it lands out. Whose point?',
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: null,
                          child: Text('Your team'),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: null,
                          child: Text('Other team'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    );
  }
}
