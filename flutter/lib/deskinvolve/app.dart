import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about.dart';
import 'home.dart';
import 'look.dart';
import 'mac_permissions.dart';
import 'own_click.dart';
import 'quality.dart';
import 'words.dart';

/// What both sides need from the core.

/// English unless Hindi was chosen here.
Words currentWords() =>
    Words(bind.mainGetLocalOption(key: kCommConfKeyLang) == 'hi');

Future<void> chooseLanguage(bool hindi) async {
  final lang = hindi ? 'hi' : 'en';
  await bind.mainSetLocalOption(key: kCommConfKeyLang, value: lang);
  await bind.mainChangeLanguage(lang: lang);
  openSide.refresh();
}

/// Without a choice, upstream's own texts would follow the system's language.
Future<void> defaultToEnglish() async {
  if (bind.mainGetLocalOption(key: kCommConfKeyLang).isEmpty) {
    await bind.mainSetLocalOption(key: kCommConfKeyLang, value: 'en');
  }
}

/// "Smooth" was 50 at first, which needs more data than "Balanced" (`quality.dart`). Whoever chose
/// it gets the new value, once. Another choice stays as it is.
Future<void> updateOldSmooth() async {
  const done = 'smooth-updated';
  if (bind.mainGetLocalOption(key: done) == 'Y') return;
  if (Quality.isOldSmooth(
    (key) => bind.mainGetUserDefaultOption(key: key),
  )) {
    for (final option in Quality.smooth.options.entries) {
      await bind.mainSetUserDefaultOption(key: option.key, value: option.value);
    }
  }
  await bind.mainSetLocalOption(key: done, value: 'Y');
}

Future<void> openUrl(String url) async {
  try {
    await launchUrl(Uri.parse(url));
  } catch (e) {
    debugPrint('Cannot open $url: $e');
  }
}

/// "Use password" was chosen for the next connection, so its window asks for it at once.
const _passwordFirst = 'password-first';
Future<void> askPasswordFirst() =>
    bind.mainSetLocalOption(key: _passwordFirst, value: 'Y');
bool takePasswordFirst() {
  if (bind.mainGetLocalOption(key: _passwordFirst) != 'Y') return false;
  bind.mainSetLocalOption(key: _passwordFirst, value: '');
  return true;
}

final _holdUps = HoldUps();

/// Started by each window that has buttons a caller must not press.
void watchHoldUps() => _holdUps.start();

OwnClick _ownClick(Duration apart) => OwnClick(
      apart: apart,
      heldUp: () => _holdUps.now,
      ask: (connection) =>
          bind.mainGetCommon(key: 'click-ask:${connection ?? 'window'}'),
      answer: (number) => bind.mainGetCommon(key: 'click-answer:$number'),
    );

/// Whether the last click or key came from the person here and not from the caller, in the
/// window beside the session.
Future<bool> clickedHere(int connection) =>
    _madeHere(const Duration(seconds: 2), connection);

/// The same for Accept and what gives a caller more. Not while the old app for getting help runs:
/// a click of somebody who came in through it looks like one of the person here. Reject and
/// Disconnect never ask.
Future<bool> acceptedHere(
  int connection, {
  Future<bool> Function(int connection) clicked = clickedHere,
}) async {
  _restartNeeded = false;
  if (await _askOldApp() != 'no') return false;
  return await clicked(connection) && await _askOldApp() == 'no';
}

/// Before and after the question who clicked, because the old app can end or start meanwhile. The
/// core says yes for five more seconds after it was last seen.
Future<String> _askOldApp() async =>
    _oldApp = await bind.mainGetCommon(key: 'old-app');

/// The core's answer at the latest [acceptedHere].
var _oldApp = 'no';

Future<bool> _madeHere(Duration apart, int? connection) async {
  final click = _ownClick(apart);
  final here = await click.madeHere(connection);
  _restartNeeded = click.restartNeeded;
  return here;
}

var _restartNeeded = false;

/// What to say when the latest press did not count.
String pressRefused(Words words, {bool accept = false}) => _restartNeeded
    ? words.restartComputer
    : accept
        ? oldAppProblem(words, _oldApp) ?? words.acceptAgain
        : words.pressAgain;

/// Our own guard cannot see somebody who came in through the old app for getting help. [answer] is
/// that of the core: only its "no" lets a press through.
String? oldAppProblem(Words words, String answer) =>
    answer == 'no' ? null : words.session(answer) ?? words.failed;

/// The same for a button in the main window. Says so when the press did not count.
Future<bool> pressedHere() async {
  var answer = await _askOldApp();
  if (answer == 'no') {
    // As long as in the core (`AFTER_CALLER`), also after a session has ended.
    if (!await _madeHere(const Duration(seconds: 5), null)) {
      showToast(pressRefused(currentWords()));
      return false;
    }
    answer = await _askOldApp();
  }
  final oldApp = oldAppProblem(currentWords(), answer);
  if (oldApp == null) return true;
  // Long enough to read and to follow.
  showToast(oldApp, timeout: const Duration(seconds: 12));
  return false;
}

/// Before permanent access is turned off: a caller must not lock the owner out. As long after a
/// caller's click as in [pressedHere], but the person here can always do it in the end, also beside
/// the old app or when nothing answers. The core asks as well (`caller_pressed`).
Future<bool> mayTurnOff({
  required bool connected,
  void Function(String text) say = showToast,
}) async {
  final click = _ownClick(const Duration(seconds: 5));
  if (!await click.madeByCaller(null)) return true;
  // While they click on, the next press would not count either.
  final words = currentWords();
  say(connected ? words.disconnectFirst : words.pressAgain);
  return false;
}

AppInfo appInfo() => AppInfo.fromJson(
      jsonDecode(bind.mainGetCommonSync(key: 'deskinvolve-info')),
    );

String privacyUrl() => '${appInfo().website}/privacy';

void showAbout(BuildContext context) => showOurDialog(
      context,
      currentWords(),
      (_) => AboutView(
        info: appInfo(),
        open: openUrl,
        otherLicences: AppInfo.otherLicences(),
      ),
    );

/// The About page inside the settings.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => OurScreen(
        words: currentWords(),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AboutView(
            info: appInfo(),
            open: openUrl,
            otherLicences: AppInfo.otherLicences(),
          ),
        ),
      );
}

/// The numbers come from `online_state` in src/policy.rs.
SvcStatus serviceStatus(Object? number) {
  switch (number) {
    case 1:
      return SvcStatus.ready;
    case 0:
      return SvcStatus.connecting;
    case -2:
      return SvcStatus.unreadable;
    default:
      return SvcStatus.notReady;
  }
}

/// Reads the connection state once and shares it with the rest of the app. The number of open
/// video sessions also decides whether a remote mouse may use this window.
Future<int> readConnectStatus() async {
  final status =
      jsonDecode(await bind.mainGetConnectStatus()) as Map<String, dynamic>;
  stateGlobal.svcStatus.value = serviceStatus(status['status_num']);
  final sessions = status['video_conn_count'];
  if (sessions is int) stateGlobal.videoConnCount.value = sessions;
  return sessions is int ? sessions : 0;
}

Map<MacPermission, bool> readMacPermissions({required bool support}) => {
      if (isMacOS)
        for (final permission in MacPermission.needed(support: support))
          permission: _check(permission, prompt: false),
    };

bool _check(MacPermission permission, {required bool prompt}) {
  switch (permission) {
    case MacPermission.screen:
      return bind.mainIsCanScreenRecording(prompt: prompt);
    case MacPermission.control:
      return bind.mainIsProcessTrusted(prompt: prompt);
    case MacPermission.keys:
      return bind.mainIsCanInputMonitoring(prompt: prompt);
  }
}

/// The Mac lists an app only after it asked once, so ask first and then open the page.
void openMacPermission(MacPermission permission) {
  _check(permission, prompt: true);
  openUrl(permission.settingsUrl);
}

Future<void> showMacPermissions(
  BuildContext context, {
  required bool support,
}) =>
    showOurDialog(
      context,
      currentWords(),
      (context) => StreamBuilder<void>(
        stream: Stream.periodic(const Duration(seconds: 1)),
        builder: (_, __) => MacPermissionsView(
          allowed: readMacPermissions(support: support),
          controlHasSteps:
              MacPermission.controlHasSteps(Platform.operatingSystemVersion),
          onOpen: (permission) async {
            if (!support || await pressedHere()) openMacPermission(permission);
          },
          onClose: () => Navigator.of(context).pop(),
        ),
      ),
    );
