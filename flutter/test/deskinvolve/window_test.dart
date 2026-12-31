import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/deskinvolve/connection_view.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/support_view.dart';
import 'package:flutter_hbb/deskinvolve/window.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

/// What is free on real screens, in scaled units.
const freeAreasOf = {
  '1366x768 at 100%': Size(1366, 720),
  '1366x768 at 125%': Size(1092.8, 566.4),
  '1920x1080 at 150%': Size(1280, 672),
  '1920x1080 at 175%': Size(1097.1, 569.1),
  // 1024 x 640, less the menu bar and a Dock of normal size
  'small MacBook, largest text': Size(1024, 540),
};

/// A narrow window and what the frame and the title bar take of it.
const supportWindow = Size(411, 728);
const frame = Size(11, 38);

/// The logo, "Back" and the language above every side.
const top = 60;

void main() {
  setUpAll(loadFonts);

  test('the window fits on the screen, with its title bar', () {
    freeAreasOf.forEach((name, size) {
      final area = const Offset(0, 25) & size;
      // Centred by its full height, as Windows does, and left on a screen that is gone.
      for (final start in [
        Offset(400, (size.height - 728) / 2),
        const Offset(3000, 9)
      ]) {
        final window = fitted(start & supportWindow, supportWindow, [area]);
        expect(window.top, greaterThanOrEqualTo(area.top), reason: name);
        expect(window.bottom, lessThanOrEqualTo(area.bottom), reason: name);
        expect(window.left, greaterThanOrEqualTo(area.left), reason: name);
        expect(window.right, lessThanOrEqualTo(area.right), reason: name);
        expect(window.width, supportWindow.width, reason: name);
      }
    });
    // It grows again on a larger screen.
    expect(
      fitted(const Rect.fromLTWH(9, 9, 411, 540), supportWindow, [
        const Rect.fromLTWH(0, 0, 1920, 1040),
      ]),
      const Rect.fromLTWH(9, 9, 411, 728),
    );
    expect(
      fitted(const Rect.fromLTWH(9, 9, 10, 10), supportWindow, const []).size,
      supportWindow,
    );
  });

  Widget getHelp(Permanent permanent) => SupportHomeView(
        id: '123456789',
        password: 'k7m2qp',
        help: Help.idle,
        reach: Reach.ready,
        permissions: const {},
        permanent: permanent,
        updateReady: false,
        pressedHere: () async => true,
        onHelp: (_) {},
        onCancelHelp: () {},
        onNewPassword: () {},
        onCopy: (_) {},
        onFix: () {},
        onPermanent: () {},
        onAbout: () {},
        onUpdate: () {},
      );

  for (final entry in freeAreasOf.entries) {
    for (final hindi in [false, true]) {
      testWidgets(
        'ID, password and Get help show without scrolling: ${entry.key} $hindi',
        (tester) async {
          final height = entry.value.height.clamp(0, supportWindow.height);
          final size = Size(400, height - frame.height - top);
          await show(
            tester,
            getHelp(Permanent.off),
            size: size,
            hindi: hindi,
          );
          await shot(tester, 'support-${size.height.round()}-$hindi');
          for (final key in ['id', 'password', 'copy', 'get-help']) {
            final bottom = tester.getBottomLeft(find.byKey(Key(key))).dy;
            debugPrint('${entry.key} $hindi: $key ends at $bottom of $size');
            expect(bottom, lessThanOrEqualTo(size.height), reason: key);
          }
          for (final state in [Permanent.on, Permanent.unknown]) {
            await show(tester, getHelp(state), size: size, hindi: hindi);
            for (final key in [
              'id',
              'password',
              'copy',
              'permanent-line',
              'permanent',
            ]) {
              expect(find.byKey(Key(key)).hitTestable(), findsOneWidget,
                  reason: '$state $key');
            }
            final line = find.byKey(const Key('permanent-line'));
            expect(tester.getRect(line).bottom, lessThanOrEqualTo(size.height));
          }
        },
      );
    }
  }

  Future<List<String>> open(WidgetTester tester,
      {required bool outside}) async {
    final done = <String>[];
    await show(
      tester,
      Builder(
        builder: (context) => Stack(
          children: [
            Positioned(
              right: 0,
              top: 0,
              child: SizedBox(
                width: 28,
                height: 28,
                child: GestureDetector(
                  key: const Key('X'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => done.add('window closed'),
                ),
              ),
            ),
            Center(
              child: TextButton(
                onPressed: () async {
                  final answer = await showOurDialog<bool>(
                    context,
                    const Words(false),
                    (_) => const Column(
                      children: [Text('the dialog'), TextField()],
                    ),
                    clickOutsideCloses: outside,
                  );
                  done.add('answer $answer');
                },
                child: const Text('open'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('the dialog'), findsOneWidget);
    return done;
  }

  testWidgets('one click on X closes the window with a dialog open', (
    tester,
  ) async {
    for (final outside in [true, false]) {
      final done = await open(tester, outside: outside);
      await tester.tap(find.byKey(const Key('X')));
      await tester.pumpAndSettle();
      expect(done, ['window closed']);
      closeDialogs(tester.element(find.text('open')));
      await tester.pumpAndSettle();
      expect(find.text('the dialog'), findsNothing);
      expect(done, ['window closed', 'answer null']);
    }
  });

  testWidgets('a click beside a dialog closes only those that allow it', (
    tester,
  ) async {
    for (final outside in [true, false]) {
      await open(tester, outside: outside);
      await tester.tapAt(const Offset(5, 610));
      await tester.pumpAndSettle();
      expect(
        find.text('the dialog'),
        outside ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('Esc closes a dialog without an answer, also while typing', (
    tester,
  ) async {
    for (final typing in [false, true]) {
      final done = await open(tester, outside: false);
      if (typing) {
        await tester.tap(find.byType(TextField));
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('the dialog'), findsNothing);
      expect(done, ['answer null']);
    }
  });

  testWidgets('Esc rejects the question, and no single key accepts it', (
    tester,
  ) async {
    final answers = <String>[];
    await show(
      tester,
      AcceptView(
        name: 'Ravi Kumar',
        id: '123456789',
        kind: 'screen',
        onAccept: () async {
          answers.add('accept');
          return true;
        },
        onReject: () => answers.add('reject'),
      ),
      size: const Size(300, 490),
    );
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.keyY,
    ]) {
      await tester.sendKeyEvent(key);
    }
    expect(answers, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(answers, ['reject']);
  });
}
