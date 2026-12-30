import 'dart:io';

import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

enum MacPermission {
  screen('Privacy_ScreenCapture'),
  control('Privacy_Accessibility'),
  keys('Privacy_ListenEvent');

  const MacPermission(this._pane);

  final String _pane;

  /// Opens the exact page in System Settings.
  String get settingsUrl =>
      'x-apple.systempreferences:com.apple.preference.security?$_pane';

  /// What each app cannot work without.
  static List<MacPermission> needed({required bool support}) =>
      support ? const [screen, control] : const [keys];
}

/// One line per permission: a green tick, or a button that opens the exact settings page.
class MacPermissionsView extends StatelessWidget {
  const MacPermissionsView({
    super.key,
    required this.allowed,
    required this.onOpen,
    this.onClose,
  });

  final Map<MacPermission, bool> allowed;
  final void Function(MacPermission) onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.macTitle, style: Look.title),
        const SizedBox(height: 8),
        Text(words.macIntro),
        const SizedBox(height: 12),
        for (final (i, entry) in allowed.entries.indexed) ...[
          _line(words, i + 1, entry.key, entry.value),
          const SizedBox(height: 8),
        ],
        Text(words.macReopen, style: Look.small),
        if (onClose != null)
          TextButton(
            onPressed: onClose,
            child: Text(
              allowed.values.every((ok) => ok) ? words.done : words.close,
            ),
          ),
      ],
    );
  }

  Widget _line(Words words, int step, MacPermission permission, bool ok) {
    final macHindi = Platform.localeName.startsWith('hi');
    final name = {
      MacPermission.screen: words.macScreen(macHindi),
      MacPermission.control: words.macControl(macHindi),
      MacPermission.keys: words.macKeys(macHindi),
    }[permission]!;
    final why = {
      MacPermission.screen: words.macScreenWhy,
      MacPermission.control: words.macControlWhy,
      MacPermission.keys: words.macKeysWhy,
    }[permission]!;
    return Panel(
      child: Row(
        children: [
          if (ok || allowed.length == 1)
            Icon(
              ok ? Icons.check_circle : Icons.radio_button_unchecked,
              color: ok ? Look.green : Look.muted,
              size: 28,
              semanticLabel: ok ? words.allowed : null,
            )
          else
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Look.blue,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$step',
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Look.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Look.heading,
                  ),
                ),
                Text(why, style: Look.small),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (ok)
            Text(
              words.allowed,
              style: Look.small.copyWith(
                color: Look.green,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            OutlinedButton(
              key: Key('open-${permission.name}'),
              onPressed: () => onOpen(permission),
              child: Text(words.open),
            ),
        ],
      ),
    );
  }
}
