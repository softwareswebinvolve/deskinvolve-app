/// Tells a click by the person here from one a caller made through a running session. Anything but
/// a clear answer to this very question counts as the caller's.
class OwnClick {
  OwnClick({
    required this.ask,
    required this.answer,
    this.limit = const Duration(seconds: 3),
    this.every = const Duration(milliseconds: 40),
  });

  /// Asks the connection when its caller last clicked. The number of the question, or empty.
  final Future<String> Function(int connection) ask;

  /// The answer to that question in milliseconds since 1970, or empty while there is none.
  final Future<String> Function(String number) answer;
  final Duration limit;
  final Duration every;

  /// A busy computer delivers a caller's click late.
  static const apart = 500;

  Future<bool> madeHere(int connection) async {
    final pressed = DateTime.now().millisecondsSinceEpoch;
    final waiting = Stopwatch()..start();
    try {
      final number = await ask(connection).timeout(limit);
      if (number.isEmpty) return false;
      while (waiting.elapsed < limit) {
        final time = await answer(number).timeout(limit);
        if (time.isNotEmpty) return pressed - int.parse(time) > apart;
        await Future.delayed(every);
      }
    } catch (_) {}
    return false;
  }
}
