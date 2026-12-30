import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/deskinvolve/picture.dart';
import 'package:flutter_hbb/models/model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the picture that fills the window grows and shrinks in proportion', () {
    double scale(double width, double height) => ViewStyle(
          style: kRemoteViewStyleAdaptive,
          width: width,
          height: height,
          displayWidth: 1920,
          displayHeight: 1080,
        ).scale;
    expect(scale(960, 1080), 0.5);
    expect(scale(1920, 540), 0.5);
    expect(scale(3840, 2160), 2);
  });

  test('the old picture is gone until a new frame of a new session', () {
    var forgotten = 0;
    final guard = PictureGuard(() => forgotten++);
    expect(guard.newFrame(), isTrue);
    expect(guard.hidden.value, isFalse);
    expect(forgotten, 0);

    guard.sessionOver();
    expect(guard.hidden.value, isTrue);
    expect(forgotten, 1);
    // A frame that was still on its way.
    expect(guard.newFrame(), isFalse);
    expect(guard.hidden.value, isTrue);

    guard.connected();
    expect(guard.hidden.value, isTrue);
    expect(guard.newFrame(), isTrue);
    expect(guard.hidden.value, isFalse);
    // Also what arrived between the end and the new session.
    expect(forgotten, 2);
    expect(guard.newFrame(), isTrue);
    expect(forgotten, 2);
  });

  testWidgets('the cover hides all of it and takes no clicks through',
      (tester) async {
    var clicks = 0;
    final guard = PictureGuard(() {});
    await tester.pumpWidget(
      MaterialApp(
        home: CoveredPicture(
          hidden: guard.hidden,
          child: GestureDetector(
            onTap: () => clicks++,
            child: const ColoredBox(key: Key('old'), color: Colors.red),
          ),
        ),
      ),
    );
    final cover = find.byKey(const Key('cover'));
    expect(cover, findsNothing);
    await tester.tapAt(const Offset(50, 50));
    expect(clicks, 1);

    guard.sessionOver();
    await tester.pump();
    expect(cover, findsOneWidget);
    expect(tester.widget<ColoredBox>(cover).color.opacity, 1);
    expect(tester.getRect(cover), tester.getRect(find.byKey(const Key('old'))));
    await tester.tapAt(const Offset(50, 50));
    expect(clicks, 1);

    guard.connected();
    await tester.pump();
    expect(cover, findsOneWidget);
    guard.newFrame();
    await tester.pump();
    expect(cover, findsNothing);
  });

  test('no picture is ever loaded from an address, nor one of a caller', () {
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))) {
      final text = file.readAsStringSync();
      expect(
        text.contains(RegExp(r'NetworkImage|Image\.network|client\.avatar')),
        isFalse,
        reason: file.path,
      );
    }
  });
}
