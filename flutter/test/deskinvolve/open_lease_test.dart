import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_hbb/deskinvolve/open_lease.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rule 2: open is said every second, and closed is the last word',
      (tester) async {
    final said = <String>[];
    final lease = OpenLease(said.add);
    String states() => said.map((s) => s[0]).join();

    lease.open();
    await tester.pump(const Duration(milliseconds: 3500));
    expect(states(), 'YYYY');
    // A click on the Dock icon says it at once and does not double the pace.
    lease.open();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(states(), 'YYYYYY');
    lease.close();
    await tester.pump(const Duration(seconds: 30));
    expect(states(), 'YYYYYYN');

    // The next screen counts on, or the core would not listen to it.
    final next = OpenLease(said.add)..open();
    next.close();
    final numbers = [for (final s in said) int.parse(s.substring(2))];
    for (var i = 1; i < numbers.length; i++) {
      expect(numbers[i], greaterThan(numbers[i - 1]));
    }
  });

  testWidgets('rule 2: no focus event opens a window that is closing',
      (tester) async {
    final said = <String>[];
    final lease = OpenLease(said.add);
    var visible = Completer<bool>();
    Future<bool> isVisible() => visible.future;
    Future<String> after(void Function() what) async {
      said.clear();
      what();
      await tester.pump(const Duration(milliseconds: 1500));
      return said.map((s) => s[0]).join();
    }

    lease.open();
    // Before the close, with the answer after it.
    expect(await after(() => lease.focused(isVisible)), 'Y');
    expect(await after(lease.closing), 'N');
    expect(await after(() => visible.complete(true)), '');
    // While it leaves full screen: it is still visible.
    expect(await after(() => lease.focused(isVisible)), '');
    // Closed twice, or an earlier question answered after it was hidden.
    visible = Completer();
    expect(await after(lease.hidden), 'N');
    expect(await after(() => lease.focused(isVisible)), '');
    expect(await after(lease.closing), 'N');
    expect(await after(lease.hidden), 'N');
    expect(await after(() => visible.complete(true)), '');
    // A late event of the hidden window.
    visible = Completer()..complete(false);
    expect(await after(() => lease.focused(isVisible)), '');
    // A click on the Dock icon.
    visible = Completer()..complete(true);
    expect(await after(() => lease.focused(isVisible)), 'YY');
    // Something fails before it is hidden: after a while a click opens it, and nothing else does.
    expect(await after(lease.closing), 'N');
    expect(await after(() => lease.focused(isVisible)), '');
    said.clear();
    await tester.pump(const Duration(seconds: 5));
    expect(said, isEmpty);
    expect(await after(() => lease.focused(isVisible)), 'YY');
    expect(await after(lease.dispose), 'N');
    expect(await after(() => lease.focused(isVisible)), '');
  });

  testWidgets('rule 2: the last word comes also when hiding fails',
      (tester) async {
    const window = MethodChannel('window_manager');
    final messenger = tester.binding.defaultBinaryMessenger;
    final events = <String>[];
    var fails = false;
    messenger.setMockMethodCallHandler(window, (call) async {
      events.add(call.method);
      if (fails) throw PlatformException(code: 'gone');
      return null;
    });
    onMainWindowHidden = () => events.add('hidden');
    await hideMainWindow();
    expect(events, ['hide', 'hidden']);
    fails = true;
    await expectLater(hideMainWindow(), throwsA(isA<PlatformException>()));
    expect(events, ['hide', 'hidden', 'hide', 'hidden']);
    onMainWindowHidden = null;
    messenger.setMockMethodCallHandler(window, null);
  });
}
