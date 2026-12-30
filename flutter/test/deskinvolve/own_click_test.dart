import 'dart:async';
import 'dart:io';

import 'package:flutter_hbb/deskinvolve/own_click.dart';
import 'package:flutter_test/flutter_test.dart';

/// Answers like `ClickQuestion` in src/ui_cm_interface.rs.
class _Connection {
  int number = 0;
  int? answer;
  bool heldUp = false;

  void answered(int question, int before) {
    if (question == number) answer = before;
  }

  OwnClick get guard => OwnClick(
        ask: (_) async {
          answer = null;
          return '${++number}';
        },
        answer: (question) async =>
            question == '$number' && answer != null ? '$answer' : '',
        heldUp: () => heldUp,
        limit: const Duration(milliseconds: 600),
        every: const Duration(milliseconds: 5),
      );
}

void main() {
  test('normal: a click here counts, one of the caller does not', () async {
    for (final (before, here) in [
      (1000000, true),
      (5000, true),
      (3, false),
      (-200, false),
    ]) {
      final connection = _Connection();
      final result = connection.guard.madeHere(1);
      await Future.delayed(const Duration(milliseconds: 10));
      connection.answered(1, before);
      expect(await result, here);
    }
  });

  test('only a clear answer blames a caller', () async {
    for (final (before, caller) in [
      (1000000, false),
      (3, true),
      (null, false)
    ]) {
      final connection = _Connection();
      final result = connection.guard.madeByCaller(null);
      await Future.delayed(const Duration(milliseconds: 10));
      if (before != null) connection.answered(1, before);
      expect(await result, caller, reason: '$before');
    }
  });

  test('a late answer is waited for', () async {
    final connection = _Connection();
    final result = connection.guard.madeHere(1);
    // Upstream looked after 120 ms and then trusted what was there.
    await Future.delayed(const Duration(milliseconds: 300));
    connection.answered(1, 3);
    expect(await result, isFalse);
  });

  test('without an answer it does not count, and the next one can', () async {
    final connection = _Connection();
    expect(await connection.guard.madeHere(1), isFalse);
    final result = connection.guard.madeHere(1);
    await Future.delayed(const Duration(milliseconds: 10));
    connection.answered(2, 9000);
    expect(await result, isTrue);
  });

  test('the answer to an older question does not count', () async {
    final connection = _Connection();
    expect(await connection.guard.madeHere(1), isFalse);
    final result = connection.guard.madeHere(1);
    await Future.delayed(const Duration(milliseconds: 10));
    connection.answered(1, 9000);
    expect(await result, isFalse);
  });

  test('a press that was handled late does not count', () async {
    // The window did not react for 1.5 seconds, and a caller's click waited all that time.
    var time = Duration.zero;
    final holdUps = HoldUps(clock: () => time);
    void pass(int milliseconds) => time += Duration(milliseconds: milliseconds);
    for (var i = 0; i < 20; i++) {
      pass(i.isEven ? 100 : 250);
      holdUps.tick();
    }
    expect(holdUps.now, isFalse, reason: 'an ordinary busy computer');
    pass(1500);
    expect(holdUps.now, isTrue, reason: 'the press comes before the timer');
    holdUps.tick();
    expect(holdUps.now, isTrue, reason: 'or after it');

    final connection = _Connection()
      ..heldUp = true
      ..answer = 9000;
    expect(await connection.guard.madeHere(1), isFalse);
    expect(connection.number, 0);

    for (var i = 0; i < 11; i++) {
      pass(100);
      holdUps.tick();
    }
    expect(holdUps.now, isFalse, reason: 'pressing again works');
  });

  test('the timer notices a real hold-up', () async {
    final holdUps = HoldUps()..start();
    await Future.delayed(const Duration(milliseconds: 250));
    expect(holdUps.now, isFalse);
    final busy = Stopwatch()..start();
    while (busy.elapsedMilliseconds < 700) {}
    expect(holdUps.now, isTrue);
  });

  test('errors and a connection that is gone do not count', () async {
    Future<bool> made(Future<String> Function() ask, String answer) => OwnClick(
          ask: (_) => ask(),
          answer: (_) async => answer,
          heldUp: () => false,
          limit: const Duration(milliseconds: 50),
        ).madeHere(1);
    expect(await made(() async => '', '9000'), isFalse);
    expect(await made(() async => throw 'gone', '9000'), isFalse);
    expect(await made(() => Completer<String>().future, '9000'), isFalse);
    expect(await made(() async => '1', 'nonsense'), isFalse);
    // Without the process that serves callers nobody can be connected.
    expect(await made(() async => '1', OwnClick.nobody), isTrue);
  });

  test('an old server in the way asks for a restart', () async {
    var answer = OwnClick.oldServer;
    final click = OwnClick(
      ask: (_) async => '1',
      answer: (_) async => answer,
      heldUp: () => false,
    );
    expect(await click.madeHere(1), isFalse);
    expect(click.restartNeeded, isTrue);
    answer = '9000';
    expect(await click.madeHere(1), isTrue);
    expect(click.restartNeeded, isFalse);
  });

  test('a question that was asked late makes the click seem later', () async {
    Future<bool> made(String before) => OwnClick(
          ask: (_) async {
            await Future.delayed(const Duration(milliseconds: 300));
            return '1';
          },
          answer: (_) async => before,
          heldUp: () => false,
        ).madeHere(1);
    expect(await made('2200'), isFalse);
    expect(await made('9000'), isTrue);
  });

  test('the install page finds out whether a server runs', () {
    final main = File('lib/main.dart').readAsStringSync();
    final page = main.substring(main.indexOf('void runInstallPage()'));
    expect(page.substring(0, page.indexOf('_runApp(')),
        contains('await bind.mainCheckConnectStatus();'));
  });

  test('no setting switches the guard off', () {
    final page = File('lib/desktop/pages/server_page.dart').readAsStringSync();
    expect(page, contains('bool allowRemoteCMModification() => false;'));
    expect(page, isNot(contains('kOptionAllowRemoteCmModification')));
  });

  test('switches and Accept also ask for the old app, and nothing accepts more',
      () {
    final page = File('lib/desktop/pages/server_page.dart').readAsStringSync();
    expect(page, isNot(contains('Accept and Elevate')));
    final icon = page.substring(page.indexOf('? () => enabled'));
    expect(icon.substring(0, icon.indexOf(': null')), contains('accept: true'));
  });
}
