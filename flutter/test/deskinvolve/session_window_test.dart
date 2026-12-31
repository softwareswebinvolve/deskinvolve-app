import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/picture.dart';
import 'package:flutter_hbb/deskinvolve/session_dialogs.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import 'screens.dart';

class _Core extends Fake implements RustdeskImpl {
  var hindi = false;

  @override
  String translate({
    required String name,
    required String locale,
    dynamic hint,
  }) =>
      name;

  @override
  String mainGetLocalOption({required String key, dynamic hint}) =>
      key == kCommConfKeyLang && hindi ? 'hi' : '';
}

/// The window of a session before there is a picture: our light background and our dialogs.
void main() {
  final core = _Core();
  setUpAll(() async {
    await loadFonts();
    isTest = true;
    platformFFI.setBindingForTesting(core);
  });

  final cover = find.byKey(const Key('cover'));
  Color behind(WidgetTester tester) => tester.widget<ColoredBox>(cover).color;

  var clicks = 0;

  /// As in the session window: black, the picture, our cover, and the dialogs above it.
  Widget window(
    OverlayDialogManager manager, {
    required RxBool hidden,
    required RxBool waiting,
  }) {
    final keys = OverlayKeyState();
    manager.setOverlayState(keys);
    return Theme(
      data: MyTheme.lightTheme,
      child: Stack(
        children: [
          Positioned.fill(
            child: ColoredBox(
              color: kColorCanvas,
              child: CoveredPicture(
                hidden: hidden,
                waiting: waiting,
                child: GestureDetector(
                  onTap: () => clicks++,
                  child: const ColoredBox(color: kColorCanvas),
                ),
              ),
            ),
          ),
          Overlay(
            key: keys.key,
            initialEntries: [
              OverlayEntry(builder: (_) => const SizedBox.shrink()),
            ],
          ),
        ],
      ),
    );
  }

  testWidgets('light until the first frame, then the picture without a jump', (
    tester,
  ) async {
    final hidden = false.obs;
    final waiting = true.obs;
    await show(
      tester,
      window(OverlayDialogManager(), hidden: hidden, waiting: waiting),
    );
    double fade() => tester
        .widget<FadeTransition>(
          find.descendant(
            of: find.byKey(const Key('cover-fade')),
            matching: find.byType(FadeTransition),
          ),
        )
        .opacity
        .value;
    expect(behind(tester), Look.section);

    waiting.value = false;
    await tester.pump();
    expect(cover, findsNothing);
    expect(fade(), 1, reason: 'black is not seen before the picture is drawn');
    await tester.pump(CoveredPicture.fade ~/ 2);
    expect(fade(), inExclusiveRange(0, 1));
    await tester.pump(CoveredPicture.fade);
    expect(fade(), 0);

    // The session ends: covered in the very next frame, not faded.
    hidden.value = true;
    await tester.pump();
    expect(behind(tester), Look.section);
    expect(behind(tester).opacity, 1);

    // Connected again, and its first frame is still to come.
    waiting.value = true;
    hidden.value = false;
    await tester.pump();
    expect(cover, findsOneWidget);
    waiting.value = false;
    await tester.pump();
    expect(cover, findsNothing);
    await tester.pumpAndSettle();
  });

  const sentences = {
    'unknown': ('ID does not exist', 'No computer has this ID'),
    'offline': ('Remote desktop is offline', 'That computer is not reachable'),
    'lost': ('Reset by the peer', ''),
  };

  for (final hindi in [false, true]) {
    final language = hindi ? 'hi' : 'en';
    testWidgets('a refusal looks like our other dialogs: $language', (
      tester,
    ) async {
      core.hindi = hindi;
      final words = Words(hindi);
      for (final MapEntry(key: name, value: (text, english))
          in sentences.entries) {
        final waiting = true.obs;
        final manager = OverlayDialogManager()
          ..look = (dialog) => SessionDialogLook(child: dialog);
        await tester.pumpWidget(const SizedBox());
        await show(
          tester,
          window(manager, hidden: false.obs, waiting: waiting),
          size: const Size(1000, 600),
          hindi: hindi,
        );
        var ok = 0;
        msgBox(
          const Uuid().v4obj(),
          'error',
          'Connection Error',
          text,
          '',
          manager,
          onSubmit: () => ok++,
        );
        await tester.pumpAndSettle();
        await shot(tester, '$language/5-session-$name');

        final title = find.text(words.notConnected);
        expect(title, findsOneWidget, reason: name);
        final said = words.session(text)!;
        expect(find.text(said), findsWidgets, reason: name);
        if (!hindi) expect(said, contains(english));
        for (final part in [title, find.text('OK')]) {
          final style = tester
              .renderObject<RenderParagraph>(
                find.descendant(of: part, matching: find.byType(RichText)),
              )
              .text
              .style!;
          expect(style.fontFamily, Look.font, reason: '$name $part');
          expect(style.fontFamilyFallback, Look.fallback, reason: name);
        }
        final sentence = tester.widget<EditableText>(find.byType(EditableText));
        expect(sentence.style.fontFamily, Look.font);
        expect(sentence.style.color, Look.heading);
        final button = tester.widget<Material>(
          find.descendant(
            of: find.byType(ElevatedButton),
            matching: find.byType(Material),
          ),
        );
        expect(button.color, Look.blue);

        // No shade over our background, and still nothing goes through to the other computer.
        final shade = tester.widget<Container>(
          find
              .ancestor(
                of: find.byType(SessionDialogLook),
                matching: find.byType(Container),
              )
              .first,
        );
        expect(shade.color, Colors.transparent);
        waiting.value = false;
        await tester.pumpAndSettle();
        clicks = 0;
        await tester.tapAt(const Offset(20, 300));
        expect(clicks, 0);

        await tester.tap(find.text('OK'));
        await tester.pump();
        expect(ok, 1);
        await tester.tapAt(const Offset(20, 300));
        expect(clicks, 1);
        expect(title, findsNothing);
      }
    });

    testWidgets('connecting looks like our other dialogs: $language', (
      tester,
    ) async {
      core.hindi = hindi;
      final manager = OverlayDialogManager()
        ..look = (dialog) => SessionDialogLook(child: dialog);
      await show(
        tester,
        window(manager, hidden: false.obs, waiting: true.obs),
        size: const Size(1000, 600),
        hindi: hindi,
      );
      manager.showLoading('Connecting...', onCancel: () {});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await shot(tester, '$language/5-session-connecting');
      final style = tester
          .renderObject<RenderParagraph>(
            find.descendant(
              of: find.text('Connecting...'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;
      expect(style.fontFamily, Look.font);
      manager.dismissAll();
      await tester.pump();
    });
  }

  test('the session window uses both', () {
    final page = File('lib/desktop/pages/remote_page.dart').readAsStringSync();
    expect(page, contains('waiting: _ffi.ffiModel.waitForFirstImage'));
    expect(page, contains('SessionDialogLook(child: dialog)'));
  });
}
