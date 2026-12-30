import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set to a folder to also write a picture of every screen into it.
final _shots = Platform.environment['DESKINVOLVE_SHOTS'] ?? '';

Future<void> _font(String family, String file) async {
  if (!File(file).existsSync()) return;
  final loader = FontLoader(family)
    ..addFont(
      File(file).readAsBytes().then((bytes) => ByteData.view(bytes.buffer)),
    );
  await loader.load();
}

Future<void> loadFonts() async {
  await _font(Look.font, 'assets/fonts/PlusJakartaSans.ttf');
  // The apps use the system's as well.
  for (final file in [
    '/System/Library/Fonts/Kohinoor.ttc',
    '/System/Library/Fonts/Supplemental/DevanagariMT.ttc',
    'C:/Windows/Fonts/Nirmala.ttc',
    'C:/Windows/Fonts/Nirmala.ttf',
  ]) {
    if (!File(file).existsSync()) continue;
    await _font(Look.fallback.first, file);
    break;
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  await _font(
    'MaterialIcons',
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
}

const _key = Key('screen');

/// Shows [child] in a window of exactly [size].
Future<void> show(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(400, 620),
  bool hindi = false,
  bool padded = false,
  double textScale = 1,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: _key,
        child: OurScreen(
          words: Words(hindi),
          child: padded
              ? SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: child,
                )
              : child,
        ),
      ),
    ),
  );
  await tester.pump();
}

/// As a person without a mouse does it: Tab until [button] has the focus.
Future<void> tabTo(WidgetTester tester, Finder button) async {
  bool reached() {
    var found = false;
    final element = tester.element(button);
    FocusManager.instance.primaryFocus?.context?.visitAncestorElements((up) {
      found = up == element;
      return !found;
    });
    return found;
  }

  for (var i = 0; i < 40 && !reached(); i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(reached(), isTrue, reason: '$button');
}

Future<void> shot(WidgetTester tester, String name) async {
  expect(tester.takeException(), isNull, reason: name);
  if (_shots.isEmpty) return;
  await tester.runAsync(() async {
    await Future.delayed(const Duration(milliseconds: 100));
  });
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(_key));
  // Real shadows in the pictures.
  void repaint(RenderObject part) {
    part.markNeedsPaint();
    part.visitChildren(repaint);
  }

  debugDisableShadows = false;
  repaint(boundary);
  await tester.pump();
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_shots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  debugDisableShadows = true;
}
