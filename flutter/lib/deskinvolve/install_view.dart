import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

enum InstallStage { ready, installing, failed }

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

  Widget _check(
    String key,
    String label,
    bool value,
    ValueChanged<bool> onChanged,
  ) =>
      // Its own surface, or the card's white hides the highlight.
      Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          key: Key(key),
          value: value,
          onChanged: widget.busy ? null : (v) => onChanged(v == true),
          title: Text(label, style: Look.body),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
          activeColor: Look.blue,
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
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const Key('options'),
            onPressed: () => setState(() => _options = !_options),
            icon: Icon(_options ? Icons.expand_less : Icons.expand_more),
            label: Text(words.options),
          ),
        ),
        if (_options) ...[
          Text(words.folder, style: Look.small),
          SelectableText(widget.folder, style: Look.body),
          if (widget.folderWarning != null) widget.folderWarning!,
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
