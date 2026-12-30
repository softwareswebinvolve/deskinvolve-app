import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

/// Hands key events to the core one after the other. The core runs every call on a pool of
/// threads, so two calls under way at once can overtake each other: a letter gets the wrong case
/// when Shift is released too early, and a key stays down when its release comes first.
class KeyQueue {
  KeyQueue({this.patience = const Duration(seconds: 2)});

  /// A call takes well under a millisecond. After this long it will not answer any more, and the
  /// keyboard must not stay dead because of it.
  final Duration patience;

  final _waiting = Queue<(Completer<void>, Future<void> Function())>();
  final _held = <Object, Future<void> Function()>{};
  var _busy = false;

  /// Calls [send] at once when nothing is under way, otherwise when all earlier calls are done or
  /// have failed. The result is that of [send].
  Future<void> add(Future<void> Function() send) {
    final done = Completer<void>();
    _waiting.add((done, send));
    if (!_busy) unawaited(_run());
    return done.future;
  }

  /// [add] for a caller that does not wait for the result.
  void post(Future<void> Function() send) {
    unawaited(add(send).catchError((Object e) {
      debugPrint('A key event was not sent: $e');
    }));
  }

  /// Sends [key] going down or up, and remembers how to release it while it is down.
  void key(
    Object key, {
    required bool down,
    required Future<void> Function() send,
    required Future<void> Function() release,
  }) {
    if (down) {
      _held[key] = release;
    } else {
      _held.remove(key);
    }
    post(send);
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
      final (done, send) = _waiting.removeFirst();
      try {
        await send().timeout(patience);
        done.complete();
      } catch (e, st) {
        done.completeError(e, st);
      }
    }
    _busy = false;
  }
}
