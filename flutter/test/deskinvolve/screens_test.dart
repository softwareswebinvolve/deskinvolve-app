import 'package:flutter/material.dart';
import 'package:flutter_hbb/deskinvolve/about.dart';
import 'package:flutter_hbb/deskinvolve/connection_view.dart';
import 'package:flutter_hbb/deskinvolve/home.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/deskinvolve/mac_permissions.dart';
import 'package:flutter_hbb/deskinvolve/quality.dart';
import 'package:flutter_hbb/deskinvolve/session_dialogs.dart';
import 'package:flutter_hbb/deskinvolve/support_view.dart';
import 'package:flutter_hbb/deskinvolve/team_view.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'screens.dart';

/// Every screen as it looks in the window, with made-up numbers and names, in both languages, in a
/// normal and a small window and with text twice as large. Nothing may be cut off, and what a
/// person needs next must be reachable.
void main() {
  setUpAll(loadFonts);

  test('the button that has the focus looks different', () {
    for (final style in [
      Look.theme.elevatedButtonTheme.style,
      Look.theme.outlinedButtonTheme.style,
      Look.theme.textButtonTheme.style,
      Look.theme.iconButtonTheme.style,
    ]) {
      final focused = style!.side!.resolve({WidgetState.focused})!;
      expect(focused.width, greaterThan(style.side!.resolve({})!.width));
      expect(focused.color, Look.heading);
    }
  });

  Widget getHelp({
    Reach reach = Reach.ready,
    Help help = Help.idle,
    NoPassword? without,
    Permanent permanent = Permanent.off,
  }) =>
      SupportHomeView(
        id: '123456789',
        password: without == null ? 'k7m2qp' : '',
        noPassword: without ?? NoPassword.notYet,
        help: help,
        reach: reach,
        permissions: const {
          MacPermission.screen: false,
          MacPermission.control: false,
        },
        permanent: permanent,
        updateReady: false,
        pressedHere: () async => true,
        onHelp: (_) {},
        onCancelHelp: () {},
        onNewPassword: () {},
        onCopy: (_) {},
        onFix: () {},
        onPermanent: () {},
        onAbout: () {},
        onUpdate: () {},
      );

  Widget giveHelp({
    String name = 'Asha',
    bool starting = false,
    String? refusal,
    bool empty = false,
    bool needsPermission = false,
  }) =>
      TeamHomeView(
        recent: empty
            ? const []
            : const [
                RecentComputer(
                  id: '123456789',
                  name: 'Front desk PC',
                  online: true,
                ),
                RecentComputer(id: '987654321', name: '', online: false),
              ],
        quality: Quality.balanced,
        staffName: name,
        starting: starting,
        refusal: refusal,
        nameAllowed: (_) => true,
        updateReady: false,
        needsPermission: needsPermission,
        onConnect: (_) async {},
        onPassword: (_) async {},
        onFiles: (_) async {},
        onRemove: (_) {},
        onQuality: (_) {},
        onStaffName: (_) {},
        onFixPermission: () {},
        onAbout: () {},
        onUpdate: () {},
      );

  const refusal =
      'Somebody is connected to this computer, or wants to be. End that first, then connect.';
  const old =
      'The old DeskInvolveSupport app is still running on this computer. Quit or uninstall it, then try again.';

  /// The main window, on one side.
  final sides = <String, (Side, Widget Function(Words), String, List<String>)>{
    '1-first': (Side.choice, (_) => const SizedBox(), 'off', ['giveHelp']),
    '1-first-permanent': (
      Side.choice,
      (_) => const SizedBox(),
      'on',
      ['permanent-line'],
    ),
    '2-get-help': (
      Side.getHelp,
      (_) => getHelp(),
      'off',
      ['back', 'copy', 'get-help', 'permanent-allow'],
    ),
    '2-get-help-connected': (
      Side.getHelp,
      (_) => getHelp(without: NoPassword.connected),
      'off',
      ['known-note'],
    ),
    '2-get-help-getting-ready': (
      Side.getHelp,
      (_) => getHelp(without: NoPassword.notYet),
      'off',
      ['reach'],
    ),
    '2-get-help-slow': (
      Side.getHelp,
      (_) => getHelp(without: NoPassword.slow),
      'off',
      ['known-note'],
    ),
    '2-get-help-not-yet': (
      Side.getHelp,
      (_) => getHelp(without: NoPassword.helping),
      'off',
      ['known-note'],
    ),
    '2-get-help-old-app': (
      Side.getHelp,
      (_) => getHelp(without: NoPassword.oldApp, permanent: Permanent.on),
      'on',
      ['blocked', 'permanent-line'],
    ),
    '2-get-help-no-internet': (
      Side.getHelp,
      (_) => getHelp(reach: Reach.noServer),
      'off',
      ['reach'],
    ),
    '2-get-help-turned-off': (
      Side.getHelp,
      (_) => getHelp(reach: Reach.paused),
      'off',
      ['turn-on'],
    ),
    '2-get-help-mac-first': (
      Side.getHelp,
      (_) => getHelp(reach: Reach.needsPermission),
      'off',
      ['allow'],
    ),
    '2-get-help-waiting': (
      Side.getHelp,
      (_) => getHelp(help: Help.waiting),
      'off',
      ['copy'],
    ),
    '2-get-help-missed': (
      Side.getHelp,
      (_) => getHelp(help: Help.missed),
      'off',
      ['help-problem', 'get-help'],
    ),
    '2-get-help-permanent': (
      Side.getHelp,
      (_) => getHelp(permanent: Permanent.on),
      'on',
      ['permanent-line', 'permanent', 'copy'],
    ),
    '2-get-help-permanent-unknown': (
      Side.getHelp,
      (_) => getHelp(permanent: Permanent.unknown),
      '',
      ['permanent-line', 'permanent'],
    ),
    '3-give-help': (
      Side.giveHelp,
      (_) => giveHelp(),
      'off',
      ['back', 'connect', 'password-first'],
    ),
    '3-give-help-first-time': (
      Side.giveHelp,
      (_) => giveHelp(name: '', empty: true, needsPermission: true),
      'off',
      ['staff-name', 'connect'],
    ),
    '3-give-help-starting': (
      Side.giveHelp,
      (_) => giveHelp(starting: true),
      'off',
      ['connect'],
    ),
    '3-give-help-refused': (
      Side.giveHelp,
      (words) => giveHelp(refusal: words.session(refusal)),
      'off',
      ['refusal'],
    ),
    '3-give-help-old-app': (
      Side.giveHelp,
      (words) => giveHelp(refusal: words.session(old)),
      'on',
      ['refusal', 'permanent-line'],
    ),
  };

  const pinned = ['back', 'permanent-line', 'permanent'];

  const windows = {
    'normal': (Size(800, 560), 1.0),
    'small': (Size(400, 500), 1.0),
    'text200': (Size(800, 560), 2.0),
    'small-text200': (Size(400, 500), 2.0),
  };

  for (final hindi in [false, true]) {
    final language = hindi ? 'hi' : 'en';
    for (final MapEntry(key: window, value: (size, scale)) in windows.entries) {
      testWidgets('the main window: $language $window', (tester) async {
        for (final MapEntry(key: name, value: (side, screen, permanent, keys))
            in sides.entries) {
          await tester.pumpWidget(const SizedBox());
          await show(
            tester,
            HomeSides(
              words: () => Words(hindi),
              getHelp: (_) => screen(Words(hindi)),
              giveHelp: (_) => screen(Words(hindi)),
              permanent: () async => permanent,
              sessions: 0.obs,
              onEndSessions: () {},
              onSay: (_) {},
              onLanguage: (_) {},
              onAbout: () {},
            ),
            size: size,
            hindi: hindi,
            textScale: scale,
          );
          openSide.value = side;
          await tester.pump();
          await tester.pump();
          await shot(tester, '$language/$name-$window');
          for (final key in keys) {
            final found = find.byKey(Key(key));
            final reason = '$name $key';
            // In a normal window nobody scrolls for it, and for these in none.
            final atOnce = window == 'normal' || pinned.contains(key);
            if (!atOnce) {
              await tester.ensureVisible(found);
              await tester.pump();
            }
            expect(found.hitTestable(), findsOneWidget, reason: reason);
            final where = tester.getRect(found);
            expect(tester.takeException(), isNull, reason: reason);
            expect(where.left, greaterThanOrEqualTo(0), reason: reason);
            expect(where.right, lessThanOrEqualTo(size.width), reason: reason);
            if (atOnce) {
              expect(where.top, greaterThanOrEqualTo(0), reason: reason);
              expect(where.bottom, lessThanOrEqualTo(size.height),
                  reason: reason);
            }
          }
        }
        await tester.pumpWidget(const SizedBox());
      });
    }

    for (final scale in [1.0, 2.0]) {
      final large = scale == 1 ? '' : '-text200';
      testWidgets('the window beside a session: $language$large',
          (tester) async {
        for (final kind in ['screen', 'file', 'camera', 'terminal', 'port']) {
          await tester.pumpWidget(const SizedBox());
          await show(
            tester,
            AcceptView(
              name: 'Asha',
              id: '987654321',
              kind: kind,
              onAccept: () async => true,
              onReject: () {},
            ),
            size: const Size(300, 490),
            hindi: hindi,
            textScale: scale,
          );
          await tester.pump(const Duration(milliseconds: 500));
          await shot(tester, '$language/4-question-$kind$large');
          for (final key in ['accept', 'reject']) {
            final where = tester.getRect(find.byKey(Key(key)));
            expect(where.bottom, lessThanOrEqualTo(490), reason: '$kind $key');
          }
        }
        for (final connected in [true, false]) {
          await show(
            tester,
            ConnectedBar(
              names: 'Asha',
              connected: connected,
              open: false,
              onDisconnect: () {},
              onDetails: () {},
              onDrag: () {},
            ),
            size: const Size(300, ConnectedBar.height + 4),
            hindi: hindi,
            textScale: scale,
          );
          await shot(
            tester,
            '$language/4-${connected ? 'connected' : 'left'}$large',
          );
          expect(find.byKey(const Key('disconnect')).hitTestable(),
              findsOneWidget);
        }
      });

      testWidgets('the small windows over ours: $language$large',
          (tester) async {
        final dialogs = <String, Widget>{
          '5-waiting-for-accept': AskInView(
            wrongPassword: false,
            passwordFirst: false,
            onPassword: (_) {},
            onCancel: () {},
          ),
          '5-password': AskInView(
            key: const Key('first'),
            wrongPassword: false,
            passwordFirst: true,
            onPassword: (_) {},
            onCancel: () {},
          ),
          '5-wrong-password': AskInView(
            key: const Key('wrong'),
            wrongPassword: true,
            passwordFirst: false,
            onPassword: (_) {},
            onCancel: () {},
          ),
          '5-link': AskToConnectView(
            id: '123456789',
            name: 'Asha',
            nameAllowed: (_) => true,
            onAnswer: (_, __) {},
          ),
          '2-end-and-back': EndView(onAnswer: (_) {}),
          '5-remove': RemoveView(name: 'Front desk PC', onAnswer: (_) {}),
          for (final steps in [false, true])
            '2-mac-permissions${steps ? '-27.3' : ''}': MacPermissionsView(
              key: ValueKey(steps),
              controlHasSteps: steps,
              allowed: const {
                MacPermission.screen: true,
                MacPermission.control: false,
              },
              onOpen: (_) {},
              onClose: () {},
            ),
          for (var step = 1; step <= MacOverrideStep.last; step++)
            '2-mac-permissions-27.3-step-$step': MacOverrideStep(
              step: step,
              macHindi: hindi,
              onStep: (_) {},
            ),
          '3-mac-permission': MacPermissionsView(
            controlHasSteps: true,
            allowed: const {MacPermission.keys: false},
            onOpen: (_) {},
            onClose: () {},
          ),
          '2-permanent-access': PermanentAccessView(
            state: Permanent.off,
            needsInstall: false,
            onMac: false,
            pressedHere: () async => true,
            mayTurnOff: () async => true,
            makePassword: () async => '',
            turnOff: () async => true,
            onInstall: () {},
            onCopy: (_) {},
            onClose: () {},
          ),
          '6-about': AboutView(
            info: const AppInfo(
              name: 'DeskInvolve',
              version: '1.1.0',
              basedOn: '1.5.5',
              website: 'https://desk.webinvolve.com',
              source: 'https://example.com/tree/abc',
            ),
            open: (_) {},
            otherLicences: Uri.file('/licences.txt'),
          ),
        };
        for (final entry in dialogs.entries) {
          await tester.pumpWidget(const SizedBox());
          await show(
            tester,
            entry.value,
            padded: true,
            size: Size(420, scale == 1 ? 440 : 760),
            hindi: hindi,
            textScale: scale,
          );
          await shot(tester, '$language/${entry.key}$large');
        }
      });
    }
  }
}
