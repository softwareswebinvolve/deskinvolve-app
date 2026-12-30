import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hbb/common.dart' show OverlayDialogManager, isTest;
import 'package:flutter_hbb/deskinvolve/app.dart';
import 'package:flutter_hbb/deskinvolve/window.dart';
import 'package:flutter_hbb/deskinvolve/connection_screen.dart';
import 'package:flutter_hbb/deskinvolve/connection_view.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/chat_model.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

class _Core extends Fake implements RustdeskImpl {
  var oldApp = 'no';
  final accepted = <int>[];

  @override
  bool isIncomingOnly({dynamic hint}) => false;

  @override
  String translate({
    required String name,
    required String locale,
    dynamic hint,
  }) =>
      name;

  @override
  Future<String> mainGetCommon({required String key, dynamic hint}) async =>
      key == 'old-app' ? oldApp : '';

  @override
  Future<void> cmLoginRes({
    required int connId,
    required bool res,
    dynamic hint,
  }) async =>
      accepted.add(connId);
}

class _Chat extends Fake implements ChatModel {
  @override
  void updateConnIdOfKey(MessageKey key) {}
}

class _Session extends Fake implements FFI {
  @override
  final chatModel = _Chat();
  @override
  final dialogManager = OverlayDialogManager();

  @override
  Future<bool> invokeMethod(String method, [dynamic arguments]) async => true;
}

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

  Widget bar({
    bool connected = true,
    bool ending = false,
    String names = 'Ravi Kumar',
  }) =>
      ConnectedBar(
        ending: ending,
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

  testWidgets('no Accept beside the old app, but Reject always works',
      (tester) async {
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    const old = 'The old DeskInvolveSupport app is still running.';
    const unknown = 'DeskInvolve cannot check this computer right now.';
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      for (final scale in [1.0, 2.0]) {
        for (final (answer, sentence) in [
          (old, words.oldApp(mac: Platform.isMacOS)),
          (unknown, words.session(unknown)!),
          ('', words.failed),
          ('no', null),
        ]) {
          calls.clear();
          core.oldApp = answer;
          await tester.pumpWidget(const SizedBox());
          await show(
            tester,
            AcceptView(
              name: 'Ravi Kumar',
              id: '987654321',
              kind: 'screen',
              onAccept: () async {
                final here = await acceptedHere(7, clicked: (_) async => true);
                if (here) calls.add('accept');
                return here;
              },
              refused: (words) => pressRefused(words, accept: true),
              onReject: () => calls.add('reject'),
            ),
            size: const Size(300, 490),
            hindi: hindi,
            textScale: scale,
          );
          await tester.tap(find.byKey(const Key('accept')));
          await tester.pumpAndSettle();
          expect(calls, sentence == null ? ['accept'] : isEmpty);
          if (sentence != null) {
            final said = find.text(sentence);
            expect(said, findsOneWidget);
            final scroll = tester.getRect(find.byType(SingleChildScrollView));
            expect(tester.getRect(said).top, greaterThanOrEqualTo(scroll.top));
            expect(
              tester.getRect(said).bottom,
              lessThanOrEqualTo(scroll.bottom),
              reason: '$hindi $scale $answer',
            );
          }
          if (answer == old) {
            await shot(tester,
                'accept-old-app-${hindi ? 'hi' : 'en'}-${scale.round()}');
          }
          calls.clear();
          await tester.tap(find.byKey(const Key('reject')));
          expect(calls, ['reject'], reason: answer);
        }
      }
    }
    // An old answer does not explain a later press that a caller made.
    core.oldApp = old;
    expect(await acceptedHere(7, clicked: (_) async => true), isFalse);
    // It ends or starts while the core finds out who clicked.
    for (final (before, after) in [(old, 'no'), ('no', old)]) {
      core.oldApp = before;
      final here = await acceptedHere(7, clicked: (_) async {
        core.oldApp = after;
        return true;
      });
      expect(here, isFalse, reason: '$before, then $after');
      expect(pressRefused(Words.english, accept: true),
          Words.english.oldApp(mac: Platform.isMacOS));
    }
    core.oldApp = 'no';
    expect(await acceptedHere(7, clicked: (_) async => false), isFalse);
    expect(
        pressRefused(Words.english, accept: true), Words.english.acceptAgain);
  });

  test('a caller counts as connected only when the core says so', () {
    isTest = true; // no timers in the model
    addTearDown(() => isTest = false);
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    final session = _Session();
    final model = ServerModel(WeakReference(session));
    final client =
        Client(7, false, true, false, 'Asha', '987654321', false, false, false);
    model.sendLoginResponse(client, true);
    expect(core.accepted, [7]);
    expect(client.authorized, isFalse);
  });

  testWidgets('the bar with Disconnect comes when the core says so',
      (tester) async {
    isTest = true; // no timers in the model
    addTearDown(() => isTest = false);
    final core = _Core();
    platformFFI.setBindingForTesting(core);
    final session = _Session();
    final model = ServerModel(WeakReference(session));
    void fromCore({required bool authorized}) {
      final client = Client(
          7, authorized, true, false, 'Asha', '987654321', false, false, false);
      model.addConnection({'client': jsonEncode(client)});
    }

    fromCore(authorized: false);
    var state = Connections(model.clients);
    expect(state.waiting?.id, 7);
    expect(state.connected, isEmpty);
    model.sendLoginResponse(state.waiting!, true);
    expect(Connections(model.clients).waiting?.id, 7);
    fromCore(authorized: true);
    state = Connections(model.clients);
    expect(state.waiting, isNull);
    expect(state.connected.single.id, 7);
    await tester.pump(const Duration(seconds: 1));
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

  testWidgets('after the press the bar says so, and Disconnect stays',
      (tester) async {
    for (final hindi in [false, true]) {
      final words = Words(hindi);
      await show(tester, bar(ending: true), size: barSize, hindi: hindi);
      await shot(tester, 'support-ending-bar${hindi ? '-hindi' : ''}');
      expect(find.text(words.endingNow), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      calls.clear();
      await tester.tap(find.text(words.disconnect));
      expect(calls, ['disconnect']);
      await show(
        tester,
        bar(ending: true, connected: false),
        size: barSize,
        hindi: hindi,
      );
      expect(find.text(words.hasLeft), findsOneWidget);
    }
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
