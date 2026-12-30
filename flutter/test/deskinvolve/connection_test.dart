import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hbb/deskinvolve/window.dart';
import 'package:flutter_hbb/deskinvolve/connection_view.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  setUp(calls.clear);

  Widget accept({
    String name = 'Ravi Kumar',
    String kind = 'screen',
    Future<bool> Function()? onAccept,
  }) =>
      AcceptView(
        name: name,
        id: '987654321',
        kind: kind,
        onAccept: onAccept ??
            () async {
              calls.add('accept');
              return true;
            },
        onReject: () => calls.add('reject'),
      );

  Widget bar({bool connected = true, String names = 'Ravi Kumar'}) =>
      ConnectedBar(
        names: names,
        connected: connected,
        open: false,
        onDisconnect: () => calls.add('disconnect'),
        onDetails: () => calls.add('details'),
        onDrag: () {},
      );

  testWidgets('a refused Accept can ask for a restart', (tester) async {
    await show(
      tester,
      AcceptView(
        name: 'Ravi Kumar',
        id: '987654321',
        kind: 'screen',
        onAccept: () async => false,
        refused: (words) => words.restartComputer,
        onReject: () {},
      ),
      size: const Size(300, 490),
    );
    await tester.tap(find.byKey(const Key('accept')));
    await tester.pumpAndSettle();
    expect(find.text('Please restart this computer.'), findsOneWidget);
    expect(find.textContaining('Accept once more'), findsNothing);
  });

  const question = Size(300, 490);
  const barSize = Size(300, ConnectedBar.height + 4);

  testWidgets('shows who asks, and needs a click', (tester) async {
    await show(tester, accept(), size: question);
    await shot(tester, 'support-accept');
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.textContaining('987 654 321'), findsOneWidget);
    expect(find.textContaining('not checked'), findsOneWidget);
    expect(find.textContaining('Webinvolve'), findsNothing);
    expect(find.textContaining('see your screen'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const Key('reject')));
    await tester.tap(find.byKey(const Key('accept')));
    expect(calls, ['reject', 'accept']);
  });

  testWidgets('an Accept that did not count can be pressed again',
      (tester) async {
    for (final hindi in [false, true]) {
      calls.clear();
      var answer = Completer<bool>();
      await show(
        tester,
        accept(onAccept: () => answer.future),
        size: question,
        hindi: hindi,
      );
      final button = find.byKey(const Key('accept'));
      final again = find.byKey(const Key('accept-again'));
      bool usable() => tester.widget<ElevatedButton>(button).enabled;
      await tester.tap(button);
      await tester.pump();
      expect(usable(), isFalse);
      // Reject is never held up.
      await tester.tap(find.byKey(const Key('reject')));
      expect(calls, ['reject']);

      answer.complete(false);
      await tester.pump();
      expect(again, findsOneWidget);
      expect(usable(), isTrue);
      await shot(tester, 'support-accept-again${hindi ? '-hindi' : ''}');

      answer = Completer<bool>()..complete(true);
      await tester.tap(button);
      await tester.pump();
      expect(again, findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('both answers are visible with a very long name', (tester) async {
    for (final hindi in [false, true]) {
      await show(
        tester,
        accept(name: 'A very long name ' * 20),
        size: question,
        hindi: hindi,
      );
      for (final key in ['accept', 'reject']) {
        expect(
          tester.getRect(find.byKey(Key(key))).bottom,
          lessThanOrEqualTo(question.height),
          reason: '$key, hindi: $hindi',
        );
      }
      expect(tester.takeException(), isNull);
    }
    await show(tester, accept(), size: question, hindi: true);
    await shot(tester, 'support-accept-hindi');
  });

  /// Next to a session the window is higher by the bar above the question.
  testWidgets('who asks and "not checked" show without scrolling',
      (tester) async {
    for (final hindi in [false, true]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        for (final beside in [false, true]) {
          for (final kind in ['screen', 'file', 'camera', 'terminal', 'port']) {
            final above = beside ? ConnectedBar.height : 0.0;
            final size = Size(question.width, question.height + above);
            await tester.pumpWidget(const SizedBox());
            await show(
              tester,
              Column(
                children: [
                  if (beside) bar(names: 'Asha'),
                  Expanded(
                    child: AcceptView(
                      name: 'Ravi Kumar',
                      id: '987654321',
                      kind: kind,
                      showLogo: !beside,
                      onAccept: () async => true,
                      onReject: () {},
                    ),
                  ),
                ],
              ),
              size: size,
              hindi: hindi,
              textScale: scale,
            );
            await tester.pump(const Duration(milliseconds: 500));
            final reason = '$kind $scale hindi: $hindi beside: $beside';
            final scroll = tester.getRect(find.byType(SingleChildScrollView));
            for (final part in [
              find.byKey(const Key('who')),
              find.text('987 654 321'),
              find.descendant(
                of: find.byType(AcceptView),
                matching: find.byKey(const Key('not-checked')),
              ),
            ]) {
              expect(part.hitTestable(), findsOneWidget, reason: reason);
              final where = tester.getRect(part);
              expect(where.top, greaterThanOrEqualTo(scroll.top),
                  reason: reason);
              expect(where.bottom, lessThanOrEqualTo(scroll.bottom),
                  reason: reason);
            }
            // What does not fit is announced by a bar that stays.
            final more = tester
                .state<ScrollableState>(find.byType(Scrollable).first)
                .position
                .maxScrollExtent;
            if (more > 0) {
              expect(
                find.byType(RawScrollbar),
                paints
                  ..rrect(color: Look.purpleTint)
                  ..rrect(color: Look.muted),
                reason: reason,
              );
            }
            if (scale == 2 && kind == 'terminal') {
              await shot(tester,
                  'question-${beside ? 'beside-' : ''}${hindi ? 'hi' : 'en'}');
            }
          }
        }
      }
    }
  });

  testWidgets('says what they want', (tester) async {
    for (final entry in {
      'file': 'send or fetch files',
      'camera': 'Someone wants to use your camera',
      'terminal': 'Someone wants to type commands on this computer',
      'port': 'Someone wants to use your network',
    }.entries) {
      await show(tester, accept(kind: entry.key), size: question);
      expect(find.textContaining(entry.value), findsOneWidget);
    }
  });

  testWidgets('the bar says who is connected and can end it', (tester) async {
    await show(tester, bar(), size: barSize);
    await shot(tester, 'support-connected-bar');
    expect(find.text('Someone is connected'), findsOneWidget);
    await tester.tap(find.byKey(const Key('disconnect')));
    expect(calls, ['disconnect']);
    await show(
      tester,
      bar(names: 'Long name ' * 30),
      size: barSize,
      hindi: true,
    );
    await shot(tester, 'support-connected-bar-hindi');
    await show(tester, bar(connected: false), size: barSize);
    expect(find.text('They have left'), findsOneWidget);
  });

  testWidgets('the name is never presented as proven', (tester) async {
    await show(tester, bar(), size: barSize);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Name not checked'), findsOneWidget);
    await show(tester, bar(names: ''), size: barSize);
    expect(find.text('No name given'), findsOneWidget);
  });

  testWidgets('a long name never cuts "not checked"', (tester) async {
    for (final hindi in [false, true]) {
      for (final name in [
        'IndowsestNameWithoutAnySpaceAtAll',
        'रवि कुमार शर्मा ' * 10,
      ]) {
        for (final scale in [1.0, 2.0]) {
          await show(
            tester,
            bar(names: name),
            size: barSize,
            hindi: hindi,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          final warning = find.byKey(const Key('not-checked'));
          final text = tester.renderObject<RenderParagraph>(
            find.descendant(of: warning, matching: find.byType(RichText)),
          );
          expect(text.didExceedMaxLines, isFalse);
          expect(
            text.getMaxIntrinsicWidth(double.infinity),
            lessThanOrEqualTo(text.size.width),
          );
          final bounds = tester.getRect(find.byType(ConnectedBar));
          expect(bounds.contains(tester.getRect(warning).topLeft), isTrue);
          expect(bounds.contains(tester.getRect(warning).bottomRight), isTrue);
          await shot(
            tester,
            'support-connected-bar-long${hindi ? '-hindi' : ''}',
          );
        }
      }
    }
  });

  test('the bar cannot be left outside the screens', () {
    const screens = [
      Rect.fromLTWH(0, 25, 1440, 800),
      Rect.fromLTWH(1440, 0, 1000, 700),
    ];
    Offset at(double x, double y) =>
        insideAScreen(Rect.fromLTWH(x, y, 300, 100), screens);
    expect(at(1100, 40), const Offset(1100, 40));
    expect(at(-250, 40), const Offset(0, 40));
    expect(at(500, 790), const Offset(500, 725));
    expect(at(500, -60), const Offset(500, 25));
    expect(at(2400, 100), const Offset(2140, 100));
    expect(at(9000, 9000), const Offset(1140, 725));
    expect(
      insideAScreen(const Rect.fromLTWH(5, 5, 300, 100), const []),
      const Offset(5, 5),
    );
  });
}
