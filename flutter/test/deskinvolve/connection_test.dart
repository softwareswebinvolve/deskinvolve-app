import 'package:flutter/material.dart';
import 'package:flutter_hbb/deskinvolve/connection_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens.dart';

void main() {
  setUpAll(loadFonts);

  final calls = <String>[];
  setUp(calls.clear);

  Widget accept({String name = 'Ravi Kumar', String kind = 'screen'}) =>
      AcceptView(
        name: name,
        id: '987654321',
        kind: kind,
        onAccept: () => calls.add('accept'),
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

  const question = Size(300, 490);
  const barSize = Size(300, ConnectedBar.height + 4);

  testWidgets('shows who asks, and needs a click', (tester) async {
    await show(tester, accept(), size: question);
    await shot(tester, 'support-accept');
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.textContaining('987 654 321'), findsOneWidget);
    expect(find.textContaining('see your screen'), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const Key('reject')));
    await tester.tap(find.byKey(const Key('accept')));
    expect(calls, ['reject', 'accept']);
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

  testWidgets('says what they want', (tester) async {
    for (final entry in {
      'file': 'files',
      'camera': 'camera',
      'terminal': 'commands',
      'port': 'network',
    }.entries) {
      await show(tester, accept(kind: entry.key), size: question);
      expect(find.textContaining(entry.value), findsOneWidget);
    }
  });

  testWidgets('the bar says who is connected and can end it', (tester) async {
    await show(tester, bar(), size: barSize);
    await shot(tester, 'support-connected-bar');
    expect(find.text('Webinvolve is connected'), findsOneWidget);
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
    expect(find.text('Webinvolve has disconnected'), findsOneWidget);
  });
}
