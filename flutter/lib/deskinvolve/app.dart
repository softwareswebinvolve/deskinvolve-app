import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:url_launcher/url_launcher.dart';

import 'about.dart';
import 'look.dart';
import 'mac_permissions.dart';
import 'words.dart';

/// What both apps need from the core.

/// English unless Hindi was chosen here.
Words currentWords() =>
    Words(bind.mainGetLocalOption(key: kCommConfKeyLang) == 'hi');

Future<void> chooseLanguage(bool hindi) async {
  final lang = hindi ? 'hi' : 'en';
  await bind.mainSetLocalOption(key: kCommConfKeyLang, value: lang);
  await bind.mainChangeLanguage(lang: lang);
}

/// Without a choice, upstream's own texts would follow the system's language.
Future<void> defaultToEnglish() async {
  if (bind.mainGetLocalOption(key: kCommConfKeyLang).isEmpty) {
    await bind.mainSetLocalOption(key: kCommConfKeyLang, value: 'en');
  }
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

AppInfo appInfo() => AppInfo.fromJson(
      jsonDecode(bind.mainGetCommonSync(key: 'deskinvolve-info')),
    );

String privacyUrl() => '${appInfo().website}/privacy';

void showAbout(BuildContext context) => showOurDialog(
      context,
      currentWords(),
      (_) => AboutView(info: appInfo(), open: openUrl),
    );

/// The About page inside the Team app's settings.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => OurScreen(
        words: currentWords(),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AboutView(info: appInfo(), open: openUrl),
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
          onOpen: openMacPermission,
          onClose: () => Navigator.of(context).pop(),
        ),
      ),
    );
