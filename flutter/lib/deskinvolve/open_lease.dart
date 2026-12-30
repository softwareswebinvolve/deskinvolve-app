import 'dart:async';

/// Says once a second that "Get help" is open. Only then may anyone connect, so it must come from
/// the screen itself: when that hangs or is gone, the core hears nothing more and closes the door
/// (`src/policy.rs`).
class OpenLease {
  OpenLease(this._say);

  final void Function(String said) _say;
  Timer? _timer;

  /// The calls can overtake each other on their way to the core, which keeps the highest number.
  /// Counted for all screens together.
  static var _number = 0;

  void open() {
    _tell('Y');
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) => _tell('Y'));
  }

  void close() {
    _timer?.cancel();
    _timer = null;
    _tell('N');
  }

  void _tell(String state) => _say('$state ${++_number}');
}
