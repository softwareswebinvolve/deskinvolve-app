import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart' show SessionID;
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/input_model.dart';
import 'package:flutter_hbb/models/key_queue.dart';
import 'package:flutter_hbb/models/local_flutter_shortcuts.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uuid/uuid.dart';

/// Like the core: every call runs on its own, takes its own time and may fail.
class _Core extends Fake implements RustdeskImpl {
  final arrived = <String>[];
  Duration Function() delay = () => Duration.zero;
  bool Function() fails = () => false;

  Future<void> _call(String event) async {
    final fail = fails();
    await Future<void>.delayed(delay());
    if (fail) throw 'the call failed';
    arrived.add(event);
  }

  @override
  Future<void> sessionHandleFlutterKeyEvent(
          {required SessionID sessionId,
          required String character,
          required int usbHid,
          required int lockModes,
          required bool downOrUp,
          dynamic hint}) =>
      _call('${usbHid.toRadixString(16)}${downOrUp ? '+' : '-'}');

  @override
  Future<void> sessionInputKey(
          {required SessionID sessionId,
          required String name,
          required bool down,
          required bool press,
          required bool alt,
          required bool ctrl,
          required bool shift,
          required bool command,
          dynamic hint}) =>
      _call('$name${down ? '+' : press ? '!' : '-'}${shift ? ' shift' : ''}');

  @override
  String mainGetInputSource({dynamic hint}) => 'Input source 2';
  @override
  bool mainCurrentIsWayland({dynamic hint}) => false;
  @override
  String mainGetLocalOption({required String key, dynamic hint}) => '';
  @override
  Future<void> setCurSessionId(
      {required SessionID sessionId, dynamic hint}) async {}
}

class _Session extends Fake implements FFI {
  @override
  bool closed = false;
  @override
  final String id = 'test-peer';
  @override
  final SessionID sessionId = const Uuid().v4obj();
  @override
  late final FfiModel ffiModel = FfiModel(WeakReference(this));
  @override
  ConnType connType = ConnType.defaultConn;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Core core;
  late _Session session;
  late InputModel input;

  setUp(() {
    core = _Core();
    platformFFI.setBindingForTesting(core);
    session = _Session();
    input = InputModel(WeakReference(session))..keyboardMode = kKeyMapMode;
  });
  tearDown(() {
    session.closed = true;
    input.disposeRelativeMouseMode();
    LocalFlutterShortcutDispatcher.resetFiredKeys();
    session.ffiModel.dispose();
  });

  void press(PhysicalKeyboardKey key, LogicalKeyboardKey logical, bool down) =>
      input.handleKeyEvent(down
          ? KeyDownEvent(
              physicalKey: key, logicalKey: logical, timeStamp: Duration.zero)
          : KeyUpEvent(
              physicalKey: key, logicalKey: logical, timeStamp: Duration.zero));
  void shift(bool down) =>
      press(PhysicalKeyboardKey.shiftLeft, LogicalKeyboardKey.shiftLeft, down);
  void a(bool down) =>
      press(PhysicalKeyboardKey.keyA, LogicalKeyboardKey.keyA, down);

  test('fast typing arrives as it was typed, however long each call takes', () {
    fakeAsync((time) {
      final random = Random(1);
      core.delay = () => Duration(microseconds: random.nextInt(5000));
      final typed = <String>[];
      for (var i = 0; i < 200; i++) {
        shift(true);
        a(true);
        a(false);
        shift(false);
        a(true);
        a(false);
        typed.addAll(['e1+', '4+', '4-', 'e1-', '4+', '4-']);
      }
      time.elapse(const Duration(seconds: 10));
      expect(core.arrived, typed);
    });
  });

  test('a failed call loses itself only, and the others stay in order', () {
    fakeAsync((time) {
      var call = 0;
      core.fails = () => ++call == 2;
      core.delay = () => Duration(milliseconds: call.isEven ? 5 : 1);
      shift(true);
      a(true);
      a(false);
      shift(false);
      time.elapse(const Duration(seconds: 1));
      expect(core.arrived, ['e1+', '4-', 'e1-']);
    });
  });

  test('a call without an answer does not stop the keyboard', () {
    fakeAsync((time) {
      var call = 0;
      core.delay = () => Duration(hours: ++call == 1 ? 1 : 0);
      a(true);
      a(false);
      time.elapse(const Duration(seconds: 1));
      expect(core.arrived, isEmpty);
      time.elapse(const Duration(seconds: 2));
      expect(core.arrived, ['4-']);
    });
  });

  test('a press that arrives after its own release is released again', () {
    fakeAsync((time) {
      var call = 0;
      core.delay = () => Duration(seconds: ++call == 1 ? 10 : 0);
      a(true);
      a(false);
      time.elapse(const Duration(seconds: 9));
      expect(core.arrived, ['4-']);
      time.elapse(const Duration(seconds: 2));
      expect(core.arrived, ['4-', '4+', '4-']);

      // Still held down when it arrives: its release comes by itself, and only once.
      core.arrived.clear();
      call = 0;
      a(true);
      time.elapse(const Duration(seconds: 11));
      a(false);
      time.elapse(const Duration(seconds: 11));
      expect(core.arrived, ['4+', '4-']);
    });
  });

  test('what was typed while a call hung never arrives late, its releases do',
      () {
    fakeAsync((time) {
      var call = 0;
      core.delay = () => Duration(hours: ++call == 1 ? 1 : 0);
      shift(true);
      a(true);
      a(false);
      a(true);
      input.enterOrLeave(false);
      time.elapse(const Duration(seconds: 3));
      expect(core.arrived, ['4-', 'e1-', '4-']);
      // The next keys are typed again as usual.
      a(true);
      a(false);
      time.elapse(const Duration(seconds: 1));
      expect(core.arrived.skip(3), ['4+', '4-']);
      // The first Shift arrives at last.
      time.elapse(const Duration(hours: 1));
      expect(core.arrived.skip(5), ['e1+', 'e1-']);
    });
  });

  test('by key names a whole click is dropped as well', () {
    fakeAsync((time) {
      var call = 0;
      core.delay = () => Duration(hours: ++call == 1 ? 1 : 0);
      input.inputKey('VK_A', down: true, press: false);
      input.inputKey('VK_B');
      input.inputKey('VK_A', down: false, press: false);
      time.elapse(const Duration(seconds: 3));
      expect(core.arrived, ['VK_A-']);
    });
  });

  test('a key that repeats is still down, and let go when the focus leaves',
      () {
    fakeAsync((time) {
      var call = 0;
      core.delay = () => Duration(hours: ++call == 2 ? 1 : 0);
      input.inputKey('VK_A', down: true, press: false);
      input.inputKey('VK_B');
      input.inputKey('VK_A', press: true);
      input.enterOrLeave(false);
      time.elapse(const Duration(seconds: 3));
      expect(core.arrived, ['VK_A+', 'VK_A-']);
      time.elapse(const Duration(hours: 1));
    });
  });

  test('the first key is sent at once', () {
    final queue = KeyQueue();
    var sent = false;
    queue.post(() async => sent = true);
    expect(sent, isTrue);
  });

  test('leaving the window releases letters and modifiers, after their press',
      () {
    fakeAsync((time) {
      core.delay = () => const Duration(milliseconds: 3);
      shift(true);
      a(true);
      input.enterOrLeave(false);
      time.elapse(const Duration(seconds: 1));
      expect(core.arrived, ['e1+', '4+', 'e1-', '4-']);
      // Nothing is released twice.
      input.enterOrLeave(false);
      time.elapse(const Duration(seconds: 1));
      expect(core.arrived, hasLength(4));
    });
  });

  test('the same by key names, with the modifiers of the moment', () {
    fakeAsync((time) {
      core.delay = () => const Duration(milliseconds: 3);
      input.shift = true;
      input.inputKey('VK_A', down: true, press: false);
      input.shift = false;
      input.inputKey('VK_B', down: true, press: false);
      input.inputKey('VK_B', down: false, press: false);
      input.enterOrLeave(false);
      time.elapse(const Duration(seconds: 1));
      expect(core.arrived, ['VK_A+ shift', 'VK_B+', 'VK_B-', 'VK_A-']);
    });
  });

  test('the end of a session waits for the last releases, but not for ever',
      () {
    fakeAsync((time) {
      core.delay = () => const Duration(milliseconds: 3);
      var closed = false;
      a(true);
      input.enterOrLeave(false);
      input.keyQueue.flush().then((_) {
        expect(core.arrived, ['4+', '4-']);
        closed = true;
      });
      time.elapse(const Duration(milliseconds: 10));
      expect(closed, isTrue);

      core.delay = () => const Duration(hours: 1);
      closed = false;
      for (var i = 0; i < 10; i++) {
        a(true);
      }
      input.keyQueue.flush().then((_) => closed = true);
      time.elapse(const Duration(seconds: 3));
      expect(closed, isTrue);
      time.elapse(const Duration(hours: 2));
    });
  });
}
