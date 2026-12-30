import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/deskinvolve/app.dart';
import 'package:flutter_hbb/deskinvolve/install_view.dart';
import 'package:flutter_hbb/deskinvolve/look.dart';
import 'package:flutter_hbb/desktop/widgets/install_directory_confirmation.dart';
import 'package:flutter_hbb/desktop/widgets/tabbar_widget.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/state_model.dart';
import 'package:get/get.dart';
import 'package:window_manager/window_manager.dart';

class InstallPage extends StatefulWidget {
  const InstallPage({Key? key}) : super(key: key);

  @override
  State<InstallPage> createState() => _InstallPageState();
}

class _InstallPageState extends State<InstallPage> {
  final tabController = DesktopTabController(tabType: DesktopTabType.main);

  _InstallPageState() {
    Get.put<DesktopTabController>(tabController);
    const label = "install";
    tabController.add(TabInfo(
        key: label,
        label: label,
        closable: false,
        page: _InstallPageBody(
          key: const ValueKey(label),
        )));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<DesktopTabController>();
  }

  @override
  Widget build(BuildContext context) {
    return DragToResizeArea(
      resizeEdgeSize: stateGlobal.resizeEdgeSize.value,
      enableResizeEdges: windowManagerEnableResizeEdges,
      child: Container(
        child: Scaffold(
            backgroundColor: Theme.of(context).colorScheme.background,
            body: DesktopTab(controller: tabController)),
      ),
    );
  }
}

class _InstallPageBody extends StatefulWidget {
  const _InstallPageBody({Key? key}) : super(key: key);

  @override
  State<_InstallPageBody> createState() => _InstallPageBodyState();
}

class _InstallPageBodyState extends State<_InstallPageBody>
    with WindowListener {
  static const _printerStatusTimeout = Duration(seconds: 5);

  late final TextEditingController controller;
  final RxBool startmenu = true.obs;
  final RxBool desktopicon = true.obs;
  final RxBool printer = false.obs;
  final RxBool showProgress = false.obs;
  final RxBool btnEnabled = true.obs;
  final RxBool failed = false.obs;

  _InstallPageBodyState() {
    controller = TextEditingController(text: bind.installInstallPath());
    final installOptions = jsonDecode(bind.installInstallOptions());
    startmenu.value = installOptions['STARTMENUSHORTCUTS'] != '0';
    desktopicon.value = installOptions['DESKTOPSHORTCUTS'] != '0';
  }

  Future<void> _loadPrinterStatus() async {
    btnEnabled.value = false;
    showProgress.value = true;
    try {
      final status = await bind
          .mainGetCommon(key: 'is-printer-installed')
          .timeout(_printerStatusTimeout);
      printer.value = status == 'true';
      if (status != 'true' && status != 'false') {
        debugPrint('Failed to check printer installation status: $status');
      }
    } catch (e) {
      printer.value = false;
      debugPrint('Failed to check printer installation status: $e');
    } finally {
      showProgress.value = false;
      btnEnabled.value = true;
    }
  }

  @override
  void initState() {
    windowManager.addListener(this);
    super.initState();
    watchHoldUps();
    if (printer.value) {
      _loadPrinterStatus();
    }
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowClose() {
    gFFI.close();
    super.onWindowClose();
    windowManager.setPreventClose(false);
    windowManager.close();
  }

  @override
  Widget build(BuildContext context) {
    return OurScreen(
      words: currentWords(),
      background: Look.section,
      child: Obx(
        () => InstallView(
          stage: failed.value
              ? InstallStage.failed
              : showProgress.value
                  ? InstallStage.installing
                  : InstallStage.ready,
          busy: !btnEnabled.value,
          folder: controller.text,
          folderWarning:
              InstallDirectoryWarning(directoryPath: controller.text),
          desktopShortcut: desktopicon.value,
          startMenu: startmenu.value,
          onDesktopShortcut: (v) => desktopicon.value = v,
          onStartMenu: (v) => startmenu.value = v,
          onInstall: install,
          onRunOnce: bind.installShowRunWithoutInstall()
              ? null
              : () => bind.installRunWithoutInstall(),
          onLicence: () => openUrl(appInfo().licence),
          onPrivacy: () => openUrl(privacyUrl()),
        ),
      ),
    );
  }

  Future<void> install() async {
    if (!btnEnabled.value) return;
    // A caller must not install it.
    if (!await pressedHere()) return;
    if (!btnEnabled.value) return;
    final installPath = controller.text;
    do_install() async {
      btnEnabled.value = false;
      failed.value = false;
      showProgress.value = true;
      String args = '';
      if (startmenu.value) args += ' startmenu';
      if (desktopicon.value) args += ' desktopicon';
      if (printer.value) args += ' printer';
      // Today `install_me` returns at once, shows its own box on failure and ends the program.
      // "Try again" appears only once this call ends with an error instead.
      try {
        await bind.installInstallMe(options: args, path: installPath);
      } catch (e) {
        debugPrint('Cannot start the installation: $e');
        showProgress.value = false;
        btnEnabled.value = true;
        failed.value = true;
      }
    }

    btnEnabled.value = false;
    try {
      final confirmed =
          await confirmInstallDirectory(this.context, targetPath: installPath);
      if (!mounted || !confirmed) return;
      await do_install();
    } finally {
      if (mounted && !showProgress.value) btnEnabled.value = true;
    }
  }
}
