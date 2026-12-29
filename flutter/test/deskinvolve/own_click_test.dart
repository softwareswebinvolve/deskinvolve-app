import 'dart:async';
import 'dart:io';

import 'package:flutter_hbb/deskinvolve/own_click.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers like `ClickQuestion` in src/ui_cm_interface.rs.
class _Connection {
  int number = 0;
  int? answer;

  void answered(int question, int time) {
    if (question == number) answer = time;
  }

  OwnClick get guard => OwnClick(
        ask: (_) async {
          answer = null;
          return '${++number}';
        },
        answer: (question) async =>
            question == '$number' && answer != null ? '$answer' : '',
        limit: const Duration(milliseconds: 600),
        every: const Duration(milliseconds: 5),
      );
}

void main() {
  int ago(int milliseconds) =>
      DateTime.now().millisecondsSinceEpoch - milliseconds;

  test('normal: a click here counts, one of the caller does not', () async {
    for (final (time, here) in [
      (0, true),
      (ago(5000), true),
      (ago(3), false)
    ]) {
      final connection = _Connection();
      final result = connection.guard.madeHere(1);
      await Future.delayed(const Duration(milliseconds: 10));
      connection.answered(1, time);
      expect(await result, here);
    }
  });

  test('a late answer is waited for', () async {
    final connection = _Connection();
    final click = ago(3);
    final result = connection.guard.madeHere(1);
    // Upstream looked after 120 ms and then trusted what was there.
    await Future.delayed(const Duration(milliseconds: 300));
    connection.answered(1, click);
    expect(await result, isFalse);
  });

  test('without an answer it does not count, and the next one can', () async {
    final connection = _Connection();
    expect(await connection.guard.madeHere(1), isFalse);
    final result = connection.guard.madeHere(1);
    await Future.delayed(const Duration(milliseconds: 10));
    connection.answered(2, 0);
    expect(await result, isTrue);
  });

  test('the answer to an older question does not count', () async {
    final connection = _Connection();
    expect(await connection.guard.madeHere(1), isFalse);
    final result = connection.guard.madeHere(1);
    await Future.delayed(const Duration(milliseconds: 10));
    connection.answered(1, 0);
    expect(await result, isFalse);
  });

  test('errors and a connection that is gone do not count', () async {
    Future<bool> made(Future<String> Function() ask, String answer) => OwnClick(
          ask: (_) => ask(),
          answer: (_) async => answer,
          limit: const Duration(milliseconds: 50),
        ).madeHere(1);
    expect(await made(() async => '', '0'), isFalse);
    expect(await made(() async => throw 'gone', '0'), isFalse);
    expect(await made(() => Completer<String>().future, '0'), isFalse);
    expect(await made(() async => '1', 'nonsense'), isFalse);
  });

  test('no setting switches the guard off', () {
    final page = File('lib/desktop/pages/server_page.dart').readAsStringSync();
    expect(page, contains('bool allowRemoteCMModification() => false;'));
    expect(page, isNot(contains('kOptionAllowRemoteCmModification')));
  });
}
