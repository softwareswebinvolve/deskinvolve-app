import 'dart:async';

/// Called when the main window was closed and is hidden.
void Function()? onMainWindowHidden;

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

  var _closing = false;
  var _closes = 0;

  /// The window begins to close: first of all, so that nothing that goes wrong later leaves the
  /// door open. Leaving full screen takes a while and can bring a focus event.
  void closing() {
    _closing = true;
    _closes++;
    close();
  }

  /// The window is hidden now. Only a click on the Dock icon brings it back.
  void hidden() {
    _closing = false;
    close();
  }

  /// The window has the focus, which can be a late event of one that has just been closed.
  Future<void> focused(Future<bool> Function() isVisible) async {
    if (_closing) return;
    final closes = _closes;
    if (await isVisible() && closes == _closes) open();
  }

  void _tell(String state) => _say('$state ${++_number}');
}
