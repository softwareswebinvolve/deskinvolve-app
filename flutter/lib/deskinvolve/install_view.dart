import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

enum InstallStage { ready, installing, failed }

/// Asks the core to install with what is ticked. False when it could not.
Future<bool> askToInstall(
  Future<void> Function(String options) install, {
  required bool startMenu,
  required bool desktopShortcut,
  required bool printer,
}) async {
  var options = '';
  if (startMenu) options += ' startmenu';
  if (desktopShortcut) options += ' desktopicon';
  if (printer) options += ' printer';
  try {
    await install(options);
    return true;
  } catch (e) {
    debugPrint('Cannot start the installation: $e');
    return false;
  }
}

/// The one card for installing on Windows.
class InstallView extends StatefulWidget {
  const InstallView({
    super.key,
    required this.stage,
    required this.folder,
    required this.desktopShortcut,
    required this.startMenu,
    required this.onDesktopShortcut,
    required this.onStartMenu,
    required this.onInstall,
    required this.onLicence,
    required this.onPrivacy,
    this.onRunOnce,
    this.busy = false,
    this.folderWarning,
  });

  final InstallStage stage;

  /// Always Program Files: the service runs with all rights.
  final String folder;
  final Widget? folderWarning;
  final bool desktopShortcut;
  final bool startMenu;
  final ValueChanged<bool> onDesktopShortcut;
  final ValueChanged<bool> onStartMenu;
  final VoidCallback onInstall;

  /// Null when there is nothing to run without installing.
  final VoidCallback? onRunOnce;
  final VoidCallback onLicence;
  final VoidCallback onPrivacy;

  /// A question is open, so nothing may be changed.
  final bool busy;

  @override
  State<InstallView> createState() => _InstallViewState();
}

class _InstallViewState extends State<InstallView> {
  var _options = false;

  /// The boxes and the arrow of "Options" stand in one column, and their words in another.
  static const _indent = 8.0;
  static const _iconSize = 22.0;
  static const _gap = 8.0;

  Widget _line(
    String key,
    IconData icon,
    String label,
    VoidCallback? onPressed, {
    Color color = Look.text,
  }) =>
      TextButton(
        key: Key(key),
        style: TextButton.styleFrom(
          foregroundColor: color,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: _indent, vertical: 9),
          visualDensity: VisualDensity.standard,
        ).copyWith(
          side: Look.theme.textButtonTheme.style!.side,
          // No grey patch behind a row; the keyboard has the ring.
          overlayColor: WidgetStateProperty.all(Colors.transparent),
          splashFactory: NoSplash.splashFactory,
        ),
        onPressed: onPressed,
        child: Row(
          children: [
            Icon(icon, size: _iconSize, color: Look.blue),
            const SizedBox(width: _gap),
            Expanded(child: Text(label)),
          ],
        ),
      );

  Widget _check(
    String key,
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) =>
      MergeSemantics(
        child: Semantics(
          checked: value,
          child: _line(
            key,
            value ? Icons.check_box : Icons.check_box_outline_blank,
            label,
            widget.busy ? null : () => onChanged(!value),
          ),
        ),
      );

  Widget _small(String key, String label, VoidCallback onPressed) => TextButton(
        key: Key(key),
        style: ButtonStyle(
          textStyle: WidgetStateProperty.all(
            const TextStyle(
              fontFamily: Look.font,
              fontFamilyFallback: Look.fallback,
              fontSize: 12.5,
            ),
          ),
        ),
        onPressed: onPressed,
        child: Text(label),
      );

  List<Widget> _form(Words words) => [
        if (widget.stage == InstallStage.failed) ...[
          Text(
            words.installFailed,
            key: const Key('install-failed'),
            textAlign: TextAlign.center,
            style: Look.body.copyWith(
              color: Look.heading,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
        ],
        ElevatedButton(
          key: const Key('install'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: widget.busy ? null : widget.onInstall,
          child: Text(
            widget.stage == InstallStage.failed
                ? words.tryAgain
                : words.install,
            style: const TextStyle(fontSize: 17),
          ),
        ),
        if (widget.onRunOnce != null) ...[
          const SizedBox(height: 4),
          Center(
            child: TextButton(
              key: const Key('run-once'),
              onPressed: widget.busy ? null : widget.onRunOnce,
              child: Text(words.runOnce),
            ),
          ),
        ],
        const SizedBox(height: 10),
        _check(
          'desktop-shortcut',
          words.desktopShortcut,
          widget.desktopShortcut,
          widget.onDesktopShortcut,
        ),
        _line(
          'options',
          _options ? Icons.expand_less : Icons.expand_more,
          words.options,
          () => setState(() => _options = !_options),
        ),
        if (_options) ...[
          // Fixed on purpose, so it is only told.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _indent + _iconSize + _gap,
              4,
              _indent,
              4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(words.folder, style: Look.small),
                Text(widget.folder, key: const Key('folder'), style: Look.body),
                if (widget.folderWarning != null) widget.folderWarning!,
              ],
            ),
          ),
          _check(
            'start-menu',
            words.startMenuShortcut,
            widget.startMenu,
            widget.onStartMenu,
          ),
        ],
      ];

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Sheet(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: Logo()),
                const SizedBox(height: 18),
                Text(
                  words.installTitle,
                  textAlign: TextAlign.center,
                  style: Look.title.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 6),
                Text(words.installLine, textAlign: TextAlign.center),
                const SizedBox(height: 22),
                if (widget.stage == InstallStage.installing) ...[
                  const LinearProgressIndicator(
                    key: Key('install-progress'),
                    color: Look.blue,
                    backgroundColor: Look.tint,
                  ),
                  const SizedBox(height: 10),
                  Text(words.installing, textAlign: TextAlign.center),
                ] else
                  ..._form(words),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    _small('licence', words.licenceLink, widget.onLicence),
                    _small('privacy', words.privacyLink, widget.onPrivacy),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
