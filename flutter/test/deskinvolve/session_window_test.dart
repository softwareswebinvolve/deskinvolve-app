import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/overlay.dart';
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

  Widget Function(Widget) look(RxBool hidden, RxBool waiting) =>
      (dialog) => SessionDialogLook(
            hidden: hidden,
            waiting: waiting,
            child: dialog,
          );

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

  final fading = find.byKey(const Key('cover-fade'));
  double fade(WidgetTester tester) => tester.widget<Opacity>(fading).opacity;

  /// As `buildBody` in the session window: the first frame puts everything under another parent.
  Widget body(RxBool hidden, RxBool waiting) => Obx(() {
        Widget inside() => CoveredPicture(
              hidden: hidden,
              waiting: waiting,
              child: const ColoredBox(color: kColorCanvas),
            );
        return waiting.isTrue
            ? inside()
            : BlockableOverlay(
                state: BlockableOverlayState(),
                underlying: inside(),
              );
      });

  testWidgets('light until the first frame, then it fades to the picture', (
    tester,
  ) async {
    final hidden = false.obs;
    final waiting = true.obs;
    await show(tester, body(hidden, waiting));
    expect(behind(tester), Look.section);
    final before = tester.element(find.byType(CoveredPicture));

    waiting.value = false;
    await tester.pump();
    expect(before.mounted, isFalse, reason: 'built anew, as in the window');
    expect(cover, findsNothing);
    expect(fade(tester), 1, reason: 'no black before the picture is drawn');
    await tester.pump(CoveredPicture.fade ~/ 2);
    expect(fade(tester), inExclusiveRange(0, 1));
    await tester.pump(CoveredPicture.fade);
    expect(fading, findsNothing);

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
    expect(fade(tester), 1);
    await tester.pumpAndSettle();
    expect(fading, findsNothing);
  });

  testWidgets('the light always goes, whatever happens during the fade', (
    tester,
  ) async {
    final hidden = false.obs;
    final waiting = false.obs;
    // A tab from another window: the picture is there from the start.
    await show(tester, body(hidden, waiting));
    expect(cover, findsNothing);
    await tester.pump(CoveredPicture.fade ~/ 2);
    // Built again half-way, by the same parent and by a new one.
    (tester.element(find.byType(CoveredPicture)) as StatelessElement)
        .markNeedsBuild();
    await tester.pump(CoveredPicture.fade ~/ 4);
    expect(fade(tester), lessThan(0.5), reason: 'goes on, not from the start');
    await show(tester, body(hidden, waiting));
    await tester.pump(CoveredPicture.fade ~/ 2);
    // And the session ends and comes back half-way.
    hidden.value = true;
    await tester.pump();
    expect(cover, findsOneWidget);
    hidden.value = false;
    await tester.pump();
    await tester.pump(CoveredPicture.fade);
    await tester.pump(CoveredPicture.fade);
    expect(cover, findsNothing);
    expect(fading, findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a shade behind a dialog only over a live picture', (
    tester,
  ) async {
    core.hindi = false;
    final hidden = false.obs;
    final waiting = true.obs;
    final manager = OverlayDialogManager()..look = look(hidden, waiting);
    await show(tester, window(manager, hidden: hidden, waiting: waiting));
    msgBoxCommon(manager, 'Question', const Text('Sure?'), []);
    await tester.pump();
    Color shade() =>
        tester.widget<ColoredBox>(find.byKey(const Key('shade'))).color;
    expect(shade(), Colors.transparent, reason: 'no picture yet');
    waiting.value = false;
    await tester.pumpAndSettle();
    expect(shade(), Colors.black12);
    expect(tester.getRect(find.byKey(const Key('shade'))),
        tester.getRect(find.byType(CoveredPicture)));
    hidden.value = true;
    await tester.pump();
    expect(shade(), Colors.transparent, reason: 'the session is over');

    final title = tester.widget<Text>(find.text('Question')).style!;
    expect((title.fontSize, title.fontWeight), (18, FontWeight.w700));
    manager.dismissAll();
    await tester.pump();

    // A click beside the dialog still closes it where that was asked for.
    hidden.value = false;
    manager.show(
      (_, __, ___) => const CustomAlertDialog(content: Text('Beside')),
      clickMaskDismiss: true,
    );
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.text('Beside')));
    await tester.pump();
    expect(find.text('Beside'), findsOneWidget);
    await tester.tapAt(const Offset(10, 300));
    await tester.pump();
    expect(find.text('Beside'), findsNothing);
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
        final manager = OverlayDialogManager()..look = look(false.obs, waiting);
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

        // Nothing goes through to the other computer.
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
      final manager = OverlayDialogManager()..look = look(false.obs, true.obs);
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
    for (final part in ['CoveredPicture(', 'SessionDialogLook(']) {
      expect(
        page.replaceAll(RegExp(r'\s+'), ''),
        contains('${part}hidden:_ffi.ffiModel.picture.hidden,'
            'waiting:_ffi.ffiModel.waitForFirstImage,'),
      );
    }
  });
}
