import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws the pictures `deskinvolve/icons.py` turns into icon files.
void main() {
  final out = Platform.environment['DESKINVOLVE_ICONS'] ?? '';

  testWidgets('icons from the one SVG', (tester) async {
    tester.view.physicalSize = const Size(1024, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const key = Key('icon');

    Future<void> draw(String name, Color? tile, ColorFilter? filter) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: Center(
              child: Container(
                // The empty border macOS expects around an icon.
                width: tile == null ? 1024 : 824,
                height: tile == null ? 1024 : 824,
                padding: EdgeInsets.all(tile == null ? 40 : 150),
                decoration: tile == null
                    ? null
                    : BoxDecoration(
                        color: tile,
                        borderRadius: BorderRadius.circular(185),
                      ),
                child: SvgPicture.asset(
                  'assets/deskinvolve_mark.svg',
                  colorFilter: filter,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$out/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }

    // White for customers, dark for the team: easy to tell apart.
    await draw('support', Colors.white, null);
    await draw('team', Look.heading, null);
    await draw('mark', null, null);
    await draw(
      'mono',
      null,
      const ColorFilter.mode(Colors.black, BlendMode.srcIn),
    );
  }, skip: out.isEmpty);
}
