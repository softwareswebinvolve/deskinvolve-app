import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/deskinvolve/home.dart';
import 'package:flutter_hbb/deskinvolve/open_lease.dart';
import 'package:flutter_hbb/deskinvolve/words.dart';
import 'package:flutter_hbb/desktop/pages/desktop_setting_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/generated_bridge.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'screens.dart';

/// Stands in for the real screen, with its real lease.
class _GetHelp extends StatefulWidget {
  const _GetHelp(this.said);

  final List<String> said;

  @override
  State<_GetHelp> createState() => _GetHelpState();
}

class _GetHelpState extends State<_GetHelp> {
  late final _lease = OpenLease(widget.said.add);

  @override
  void initState() {
    super.initState();
    _lease.open();
  }

  @override
  void dispose() {
    _lease.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Text('ID and password');
}

class _Core extends Fake implements RustdeskImpl {
  @override
  String mainGetBuildinOption({required String key, dynamic hint}) => '';
  @override
  bool isDisableSettings({dynamic hint}) => false;
  @override
  bool isDisableAccount({dynamic hint}) => true;
  @override
  bool isIncomingOnly({dynamic hint}) => false;
  @override
  bool isOutgoingOnly({dynamic hint}) => false;
}

void main() {
  setUpAll(loadFonts);

  final said = <String>[];
  final left = <Side>[];
  var hindi = false;
  String states() => said.map((s) => s[0]).toSet().join();

  Widget home() => HomeSides(
        words: () => Words(hindi),
        getHelp: (_) => _GetHelp(said),
        giveHelp: (_) => const Text('Connect'),
        onLanguage: (value) {
          hindi = value;
          openSide.refresh();
        },
        onBack: left.add,
      );

  setUp(() {
    said.clear();
    left.clear();
    hindi = false;
  });

  testWidgets('rules 1, 2 and 15: only one click on Get help opens the door',
      (tester) async {
    await show(tester, home());
    await shot(tester, 'home');
    await tester.pump(const Duration(seconds: 3));
    expect(said, isEmpty, reason: 'after the start');

    await tester.tap(find.byKey(const Key('giveHelp')));
    await tester.pump();
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('ID and password'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(said, isEmpty, reason: 'on Give help');
    await tester.tap(find.byKey(const Key('back')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('getHelp')));
    await tester.pump();
    expect(find.text('ID and password'), findsOneWidget);
    expect(find.text('Connect'), findsNothing);
    expect(states(), 'Y');
    await tester.tap(find.byKey(const Key('back')));
    await tester.pump();
    expect(said.last[0], 'N', reason: 'at once');
    final last = said.last;
    await tester.pump(const Duration(seconds: 30));
    expect(said.last, last);
    expect(left, [Side.giveHelp, Side.getHelp]);
  });

  testWidgets('a new window starts with the choice', (tester) async {
    await show(tester, home());
    await tester.tap(find.byKey(const Key('getHelp')));
    await tester.pump();
    await show(tester, const SizedBox());
    expect(said.last[0], 'N');
    expect(openSide.value, Side.choice);
    await show(tester, home());
    expect(find.byKey(const Key('getHelp')), findsOneWidget);
  });

  testWidgets('the choice in Hindi and in a small window', (tester) async {
    await show(tester, home(), size: const Size(320, 360));
    await tester.tap(find.text('हिन्दी'));
    await tester.pump();
    expect(find.text('मदद लें'), findsOneWidget);
    await shot(tester, 'home-hindi');
    await tester.ensureVisible(find.byKey(const Key('giveHelp')));
    await tester.tap(find.byKey(const Key('giveHelp')));
    await tester.pump();
    expect(find.text('वापस'), findsOneWidget);
    await tester.tap(find.byKey(const Key('back')));
    await tester.pump();
  });

  test('the settings open on Give help only, without the other side', () {
    isTest = true;
    platformFFI.setBindingForTesting(_Core());
    expect(DesktopSettingPage.tabKeys, isNot(contains(SettingsTabKey.safety)));
    expect(DesktopSettingPage.tabKeys, contains(SettingsTabKey.display));

    final tabs = DesktopTabController(tabType: DesktopTabType.main);
    Get.put<DesktopTabController>(tabs);
    addTearDown(() => Get.delete<DesktopTabController>());
    addTearDown(() => openSide.value = Side.choice);
    for (final side in [Side.choice, Side.getHelp]) {
      openSide.value = side;
      DesktopTabPage.onAddSetting();
      expect(tabs.length, 0, reason: side.name);
    }
    openSide.value = Side.giveHelp;
    DesktopTabPage.onAddSetting();
    expect(tabs.length, 1);
    DesktopTabPage.closeSetting();
    expect(tabs.length, 0);
    DesktopTabPage.closeSetting();
  });
}
