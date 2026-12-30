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
}
