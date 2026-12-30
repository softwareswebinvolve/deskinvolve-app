import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

/// Hands key events to the core one after the other. The core runs every call on a pool of
/// threads, so two calls under way at once can overtake each other: a letter gets the wrong case
/// when Shift is released too early, and a key stays down when its release comes first.
class KeyQueue {
  KeyQueue({this.patience = const Duration(seconds: 2)});

  /// A call takes well under a millisecond. After this long it will not answer any more, and the
  /// keyboard must not stay dead because of it. What was typed meanwhile is dropped then: it must
  /// not arrive late, in whatever window is in front by that time. Releases are kept, so nothing
  /// stays down; a modifier that is held during all this can be lost, and has to be pressed again.
  final Duration patience;

  final _waiting = Queue<_Call>();
  final _held = <Object, Future<void> Function()>{};
  var _busy = false;

  /// Calls [send] at once when nothing is under way, otherwise when all earlier calls are done or
  /// have failed. The result is that of [send]. [typed] is for everything but releases.
  /// [ifLate] is called when [send] finishes although nobody waits for it any more.
  Future<void> add(Future<void> Function() send,
      {bool typed = false, void Function()? ifLate}) {
    final call = _Call(send, typed, ifLate);
    _waiting.add(call);
    if (!_busy) unawaited(_run());
    return call.done.future;
  }

  /// [add] for a caller that does not wait for the result.
  void post(Future<void> Function() send,
      {bool typed = false, void Function()? ifLate}) {
    unawaited(add(send, typed: typed, ifLate: ifLate).catchError((Object e) {
      debugPrint('A key event was not sent: $e');
    }));
  }

  /// Sends [key] going down or up, and remembers how to release it while it is down. [click] is
  /// both in one call.
  void key(
    Object key, {
    required bool down,
    bool click = false,
    required Future<void> Function() send,
    required Future<void> Function() release,
  }) {
    if (down) {
      _held[key] = release;
    } else if (!click) {
      // A repeated key is sent as clicks, and it is still down after them.
      _held.remove(key);
    }
    post(
      send,
      typed: down || click,
      ifLate: down
          ? () {
              // It came after its release, so the key would stay down.
              if (!_held.containsKey(key)) post(release);
            }
          : null,
    );
  }

  /// For when the releases go to another window: lets go of everything that is still down.
  void releaseHeld() {
    final releases = _held.values.toList();
    _held.clear();
    releases.forEach(post);
  }

  /// Completes when everything added so far was sent, and never later than after [patience].
  Future<void> flush() => add(() async {}).timeout(patience, onTimeout: () {});

  Future<void> _run() async {
    _busy = true;
    while (_waiting.isNotEmpty) {
      final call = _waiting.removeFirst();
      try {
        final sent = call.send();
        await sent.timeout(patience, onTimeout: () {
          sent
              .catchError((Object _) {})
              .whenComplete(() => call.ifLate?.call());
          for (final c in _waiting.where((c) => c.typed)) {
            c.done.complete();
          }
          _waiting.removeWhere((c) => c.typed);
          throw TimeoutException('No answer', patience);
        });
        call.done.complete();
      } catch (e, st) {
        call.done.completeError(e, st);
      }
    }
    _busy = false;
  }
}

class _Call {
  _Call(this.send, this.typed, this.ifLate);

  final Future<void> Function() send;
  final bool typed;
  final void Function()? ifLate;
  final done = Completer<void>();
}
