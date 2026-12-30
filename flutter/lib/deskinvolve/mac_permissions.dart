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

  /// From macOS 27.3 on `control` is on another page, with more than a switch: "System & App
  /// Protection Override". The settings program calls that page by the old name, and the new
  /// "Accessibility" is `Privacy_AccessibilityApps`, only for apps like screen readers.
  ///
  /// [system] is `Platform.operatingSystemVersion`, "Version 27.3 (Build 26C62)". A program that was
  /// built with old tools is told 16 for 26, 17 for 27 and so on.
  static bool controlHasSteps(String system) {
    final found = RegExp(r'(\d+)(?:\.(\d+))?').firstMatch(system);
    if (found == null) return false;
    var major = int.parse(found[1]!);
    if (major >= 16 && major < 26) major += 10;
    return major > 27 || (major == 27 && int.parse(found[2] ?? '0') >= 3);
  }

  /// What each app cannot work without.
  static List<MacPermission> needed({required bool support}) =>
      support ? const [screen, control] : const [keys];
}

/// One line per permission: a green tick, or a button that opens the exact settings page.
class MacPermissionsView extends StatefulWidget {
  const MacPermissionsView({
    super.key,
    required this.allowed,
    required this.controlHasSteps,
    required this.onOpen,
    this.onClose,
  });

  final Map<MacPermission, bool> allowed;
  final void Function(MacPermission) onOpen;
  final VoidCallback? onClose;

  /// [MacPermission.controlHasSteps] of this Mac.
  final bool controlHasSteps;

  @override
  State<MacPermissionsView> createState() => _MacPermissionsViewState();
}

class _MacPermissionsViewState extends State<MacPermissionsView> {
  /// The step to show for the page that was opened.
  int? _step;

  Map<MacPermission, bool> get allowed => widget.allowed;

  /// The names on the page follow the Mac's language and not ours.
  final _macHindi = Platform.localeName.startsWith('hi');

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    final steps =
        widget.controlHasSteps && allowed[MacPermission.control] == false;
    final step = steps ? _step : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.macTitle, style: Look.title),
        const SizedBox(height: 8),
        Text(steps ? words.macIntroSteps : words.macIntro),
        const SizedBox(height: 12),
        for (final (i, entry) in allowed.entries.indexed) ...[
          _line(words, i + 1, entry.key, entry.value),
          const SizedBox(height: 8),
        ],
        if (step != null) ...[
          MacOverrideStep(
            step: step,
            macHindi: _macHindi,
            onStep: (step) => setState(() => _step = step),
          ),
          const SizedBox(height: 8),
        ],
        if (widget.controlHasSteps &&
            allowed.containsKey(MacPermission.control))
          Text(words.macOverrideNote,
              key: const Key('mac-note'), style: Look.small),
        if (!widget.controlHasSteps || allowed[MacPermission.screen] != true)
          Text(words.macReopen, style: Look.small),
        if (widget.onClose != null)
          TextButton(
            onPressed: widget.onClose,
            child: Text(
              allowed.values.every((ok) => ok) ? words.done : words.close,
            ),
          ),
      ],
    );
  }

  Widget _line(Words words, int step, MacPermission permission, bool ok) {
    final name = {
      MacPermission.screen: words.macScreen(_macHindi),
      MacPermission.control: widget.controlHasSteps
          ? words.macOverride(_macHindi)
          : words.macControl(_macHindi),
      MacPermission.keys: words.macKeys(_macHindi),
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
              onPressed: () {
                widget.onOpen(permission);
                if (permission == MacPermission.control) {
                  setState(() => _step = 1);
                }
              },
              child: Text(words.open),
            ),
        ],
      ),
    );
  }
}

/// What to click on the page "System & App Protection Override", one step at a time, with a picture
/// that we draw. The page itself is beside this window meanwhile.
class MacOverrideStep extends StatelessWidget {
  const MacOverrideStep({
    super.key,
    required this.step,
    required this.macHindi,
    required this.onStep,
  });

  static const last = 3;

  final int step;
  final bool macHindi;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    final (text, more) = switch (step) {
      1 => (words.macStepAdd, words.macStepAddMore),
      2 => (words.macStepChoose(macHindi), words.macStepChooseMore(macHindi)),
      _ => (words.macStepAllow(macHindi), words.macStepAllowMore),
    };
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(words.macStep(step, last), style: Look.small),
          const SizedBox(height: 2),
          Text(
            text,
            key: Key('mac-step-$step'),
            style: Look.body.copyWith(
              fontWeight: FontWeight.w700,
              color: Look.heading,
            ),
          ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: MediaQuery.withNoTextScaling(child: _picture(words)),
          ),
          const SizedBox(height: 8),
          Text(more, style: Look.small),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                key: const Key('mac-step-back'),
                onPressed: step > 1 ? () => onStep(step - 1) : null,
                child: Text(words.back),
              ),
              TextButton(
                key: const Key('mac-step-next'),
                onPressed: step < last ? () => onStep(step + 1) : null,
                child: Text(words.next),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _picture(Words words) => Container(
        decoration: BoxDecoration(
          color: Look.tint,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Look.line),
        ),
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 4),
                    decoration: const BoxDecoration(
                      color: Look.edge,
                      shape: BoxShape.circle,
                    ),
                  ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    words.macOverride(macHindi),
                    overflow: TextOverflow.ellipsis,
                    style: Look.small.copyWith(fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...switch (step) {
              1 => [
                  _row(const Text('DeskInvolve', style: _strong)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _button('+', here: true),
                      const SizedBox(width: 6),
                      _button('−'),
                    ],
                  ),
                ],
              2 => [
                  _button(words.macChooseApps(macHindi)),
                  const SizedBox(height: 6),
                  _button(words.macOverrideAll(macHindi), here: true),
                ],
              _ => [
                  for (final point in words.macPoints(macHindi)) ...[
                    _row(
                      Row(
                        children: [
                          Expanded(child: Text(point, style: _strong)),
                          const SizedBox(width: 6),
                          _button(words.macOk(macHindi), here: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  _button(words.macAllowOverride(macHindi), here: true),
                ],
            },
          ],
        ),
      );

  static const _strong = TextStyle(
    fontSize: 11.5,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: Look.heading,
  );

  Widget _row(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      );

  /// [here] is what to click.
  Widget _button(String text, {bool here = false}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: here ? Look.blue : Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: here ? Look.blue : Look.edge),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: _strong.copyWith(color: here ? Colors.white : Look.text),
        ),
      );
}
