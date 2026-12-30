import 'dart:async';

/// Tells a click by the person here from one a caller made through a running session. Anything but
/// a clear answer to this very question counts as the caller's.
class OwnClick {
  OwnClick({
    required this.ask,
    required this.answer,
    required this.heldUp,
    this.apart = const Duration(seconds: 2),
    this.limit = const Duration(seconds: 3),
    this.every = const Duration(milliseconds: 40),
  });

  /// Asks when a caller last clicked or pressed a key: the caller of this connection, or in the
  /// main window any caller. The number of the question, or empty when it cannot be asked.
  final Future<String> Function(int? connection) ask;

  /// How many milliseconds before that question it was, [nobody] when no caller can be connected at
  /// all, or empty while there is no answer.
  final Future<String> Function(String number) answer;
  static const nobody = 'nobody';

  /// Or this: an old server is in the way, and only a restart of the computer helps.
  static const oldServer = 'old-server';

  /// Whether that was the answer to the latest question.
  bool restartNeeded = false;
  final Duration limit;
  final Duration every;

  /// A busy computer delivers a caller's click late.
  final Duration apart;

  /// The press is only known from when it reached us. After a hold-up that may be long after it.
  final bool Function() heldUp;

  Future<bool> madeHere(int? connection) async =>
      await _here(connection) ?? false;

  /// For what only takes something away from a caller. A clear answer that a caller has just clicked
  /// says yes, and nothing else does: the person here must be able to do it also when nobody answers.
  Future<bool> madeByCaller(int? connection) async =>
      await _here(connection) == false;

  /// Null when it cannot be told.
  Future<bool?> _here(int? connection) async {
    restartNeeded = false;
    // Over in a second.
    if (heldUp()) return false;
    final waiting = Stopwatch()..start();
    try {
      final number = await ask(connection).timeout(limit);
      if (number.isEmpty) return null;
      // The question was asked at most so long after the press.
      final asked = waiting.elapsedMilliseconds;
      while (waiting.elapsed < limit) {
        final before = await answer(number).timeout(limit);
        if (before == nobody) return true;
        restartNeeded = before == oldServer;
        if (restartNeeded) return null;
        if (before.isNotEmpty) {
          return int.parse(before) - asked > apart.inMilliseconds;
        }
        await Future.delayed(every);
      }
    } catch (_) {}
    return null;
  }
}

/// Notices when this program could not react for a while, by a timer that comes late.
class HoldUps {
  HoldUps({Duration Function()? clock}) : _clock = clock ?? _running();

  static Duration Function() _running() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  static const every = Duration(milliseconds: 100);
  static const _late = Duration(milliseconds: 500);

  /// What piled up meanwhile has been dealt with after this time.
  static const _settled = Duration(seconds: 1);

  final Duration Function() _clock;
  Timer? _timer;
  late var _last = _clock();
  Duration? _heldUp;

  void start() {
    if (_timer != null) return;
    _last = _clock();
    _timer = Timer.periodic(every, (_) => tick());
  }

  void tick() {
    final now = _clock();
    if (now - _last > _late) _heldUp = now;
    _last = now;
  }

  bool get now {
    // The press may be handled before the late timer.
    tick();
    return _heldUp != null && _clock() - _heldUp! < _settled;
  }
}
