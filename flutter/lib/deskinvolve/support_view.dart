import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

/// How the one-click request is doing (`State` in `src/help_request.rs`).
enum Help { idle, sending, waiting, connecting, missed, ended, offline, busy }

/// Whether this computer can be reached, and if not, why.
enum Reach { ready, starting, noServer, paused, needsPermission, unreadable }

/// Whether permanent access is on. `unknown` without an answer: never shown as off.
enum Permanent { checking, off, on, unknown }

/// `checking` while the server may still be starting.
Permanent permanentAfter(String answer, Duration open) => switch (answer) {
      'on' => Permanent.on,
      'off' => Permanent.off,
      _ => open < const Duration(seconds: 5)
          ? Permanent.checking
          : Permanent.unknown,
    };

class SupportHomeView extends StatefulWidget {
  const SupportHomeView({
    super.key,
    required this.id,
    required this.password,
    required this.help,
    required this.reach,
    required this.hindi,
    required this.permanent,
    required this.updateReady,
    required this.onHelp,
    required this.onCancelHelp,
    required this.onNewPassword,
    required this.onCopy,
    required this.onLanguage,
    required this.onFix,
    required this.onPermanent,
    required this.onAbout,
    required this.onUpdate,
    required this.pressedHere,
  });

  /// Whether the person here pressed the button. Asked before anything a caller must not do.
  /// Never asked by what makes the computer safer.
  final Future<bool> Function() pressedHere;

  /// Empty until the computer has one.
  final String id;

  /// Empty when there is none, for example while the app is turned off.
  final String password;
  final Help help;
  final Reach reach;
  final bool hindi;
  final Permanent permanent;
  final bool updateReady;

  /// Called with the name typed in, which may be empty.
  final void Function(String name) onHelp;
  final VoidCallback onCancelHelp;
  final VoidCallback onNewPassword;
  final void Function(String text) onCopy;
  final ValueChanged<bool> onLanguage;

  /// The button next to a "not ready" reason.
  final VoidCallback onFix;
  final VoidCallback onPermanent;
  final VoidCallback onAbout;
  final VoidCallback onUpdate;

  @override
  State<SupportHomeView> createState() => _SupportHomeViewState();
}

class _SupportHomeViewState extends State<SupportHomeView> {
  final _name = TextEditingController();
  final _scroll = ScrollController();
  var _copied = false;
  var _asking = false;

  @override
  void dispose() {
    _name.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// One question at a time; more presses meanwhile change nothing.
  void _guarded(VoidCallback action) async {
    if (_asking) return;
    _asking = true;
    try {
      if (await widget.pressedHere() && mounted) action();
    } finally {
      _asking = false;
    }
  }

  void _copy(Words words) async {
    // It may have changed while the question was answered.
    if (_password.isEmpty) return;
    widget.onCopy(words.copyText(Look.grouped(_id), _password));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  /// Both are invented while the settings cannot be read.
  bool get _real => widget.reach != Reach.unreadable;
  String get _id => _real ? widget.id : '';
  String get _password => _real ? widget.password : '';

  bool get _ready => widget.reach == Reach.ready && _id.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    // Get help must be in view on small screens too.
    final gap = MediaQuery.sizeOf(context).height < 560 ? 5.0 : 10.0;
    final content = SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(20, gap + 2, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Logo(height: 34, under: 'Support'),
              LanguageSwitch(hindi: widget.hindi, onChanged: widget.onLanguage),
            ],
          ),
          SizedBox(height: gap),
          _reach(words),
          SizedBox(height: gap),
          _known(words),
          Padding(
            padding: EdgeInsets.symmetric(vertical: gap / 2),
            child: Text(
              words.or,
              textAlign: TextAlign.center,
              style: Look.label,
            ),
          ),
          _webinvolve(words),
          SizedBox(height: gap),
          _scam(words),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              Visibility(
                visible: widget.permanent != Permanent.checking,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: TextButton.icon(
                  key: const Key('permanent'),
                  onPressed: widget.onPermanent,
                  icon: Icon(
                    switch (widget.permanent) {
                      Permanent.on => Icons.check_circle,
                      Permanent.unknown => Icons.help_outline,
                      _ => Icons.lock_clock_outlined,
                    },
                    size: 17,
                    color: switch (widget.permanent) {
                      Permanent.on => Look.green,
                      Permanent.unknown => Look.amberText,
                      _ => Look.blue,
                    },
                  ),
                  label: Text(switch (widget.permanent) {
                    Permanent.on => words.permanentIsOn,
                    Permanent.unknown => words.permanentUnknown,
                    _ => words.permanent,
                  }),
                ),
              ),
              TextButton(onPressed: widget.onAbout, child: Text(words.about)),
            ],
          ),
          if (widget.updateReady)
            Row(
              children: [
                Expanded(child: Text(words.update)),
                TextButton(
                  key: const Key('update'),
                  onPressed: () => _guarded(widget.onUpdate),
                  child: Text(words.download),
                ),
              ],
            ),
        ],
      ),
    );
    // When not everything fits, a bar that stays says so.
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: content,
      ),
    );
  }

  /// One line when all is well. Otherwise the reason and, if there is one, the only thing to
  /// do stand out above everything else.
  Widget _reach(Words words) {
    if (widget.reach == Reach.needsPermission) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton(
            key: const Key('allow'),
            style: _big,
            onPressed: () => _guarded(widget.onFix),
            child: Text(words.needsPermission, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 6),
          Text(
            words.needsPermissionMore,
            key: const Key('reach'),
            textAlign: TextAlign.center,
            style: Look.label,
          ),
        ],
      );
    }
    final String text;
    var color = Look.red;
    switch (widget.reach) {
      case Reach.ready:
        text = _id.isEmpty ? words.starting : words.ready;
        color = _id.isEmpty ? Look.muted : Look.green;
        break;
      case Reach.starting:
        text = words.starting;
        color = Look.muted;
        break;
      case Reach.noServer:
        text = words.noServer;
        break;
      case Reach.unreadable:
        text = words.unreadable;
        break;
      default:
        text = words.paused;
    }
    return Row(
      children: [
        Dot(color),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            text,
            key: const Key('reach'),
            style: Look.body.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ),
        if (widget.reach == Reach.paused)
          ElevatedButton(
            key: const Key('turn-on'),
            onPressed: () => _guarded(widget.onFix),
            child: Text(words.turnOn),
          ),
      ],
    );
  }

  static final _big = ButtonStyle(
    minimumSize: WidgetStateProperty.all(const Size(0, 52)),
    textStyle: WidgetStateProperty.all(
      const TextStyle(
        fontFamily: Look.font,
        fontFamilyFallback: Look.fallback,
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  /// First way: someone the person knows. Works without Webinvolve and never names it.
  Widget _known(Words words) {
    final hasPassword = _password.isNotEmpty;
    final color = _ready ? Look.heading : Look.muted;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(words.knownTitle, style: Look.title.copyWith(fontSize: 16)),
          const SizedBox(height: 6),
          Text(words.id, style: Look.label),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SelectableText(
              _id.isEmpty ? '…' : Look.grouped(_id),
              key: const Key('id'),
              maxLines: 1,
              style: TextStyle(
                fontSize: 30,
                height: 1.2,
                letterSpacing: 0.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(words.password, style: Look.label),
                    SelectableText(
                      hasPassword ? _password : '…',
                      key: const Key('password'),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 22,
                        height: 1.2,
                        letterSpacing: 3,
                        fontFeatures: Look.plainLetters,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: words.newPassword,
                color: Look.blue,
                key: const Key('new-password'),
                onPressed:
                    hasPassword ? () => _guarded(widget.onNewPassword) : null,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            key: const Key('copy'),
            onPressed: _ready && hasPassword
                ? () => _guarded(() => _copy(words))
                : null,
            icon: Icon(_copied ? Icons.check : Icons.copy, size: 17),
            label: Text(_copied ? words.copied : words.copy),
          ),
          const SizedBox(height: 6),
          Text(
            _ready ? words.shareCarefully : words.notYet,
            key: const Key('known-note'),
            textAlign: TextAlign.center,
            style: Look.label,
          ),
        ],
      ),
    );
  }

  /// Second way: one click puts this computer on Webinvolve's waiting list.
  Widget _webinvolve(Words words) {
    switch (widget.help) {
      case Help.sending:
        return _progress(words, words.sending, null);
      case Help.waiting:
        return _progress(words, words.waiting, words.waitingMore);
      case Help.connecting:
        return _progress(words, words.connecting, words.connectingMore);
      default:
    }
    final problem = {
      Help.offline: words.offline,
      Help.busy: words.busy,
      Help.ended: words.ended,
      Help.missed: words.missed,
    }[widget.help];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                problem,
                key: const Key('help-problem'),
                style: Look.body.copyWith(color: Look.red),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                controller: _name,
                enabled: _ready,
                maxLength: 60,
                decoration: InputDecoration(
                  hintText: words.yourName,
                  counterText: '',
                ),
              ),
            ),
          if (_ready)
            ElevatedButton(
              key: const Key('get-help'),
              style: _big,
              onPressed: () => _guarded(() => widget.onHelp(_name.text.trim())),
              child: Text(
                problem == null ? words.getHelp : words.askAgain,
                textAlign: TextAlign.center,
              ),
            )
          else ...[
            OutlinedButton(
              key: const Key('get-help'),
              onPressed: null,
              child: Text(words.getHelp, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 6),
            Text(
              words.notYet,
              key: const Key('help-note'),
              textAlign: TextAlign.center,
              style: Look.label,
            ),
          ],
        ],
      ),
    );
  }

  Widget _progress(Words words, String title, String? more) => Panel(
        color: Look.tint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: Look.title.copyWith(fontSize: 16)),
                ),
                TextButton(
                  onPressed: widget.onCancelHelp,
                  child: Text(words.cancel),
                ),
              ],
            ),
            if (more != null) Text(more),
          ],
        ),
      );

  Widget _scam(Words words) => Panel(
        color: Look.amberTint,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: Look.amberText,
              size: 20,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                switch (widget.permanent) {
                  Permanent.on => words.scamPermanent,
                  Permanent.off => words.scam,
                  _ => words.scamUnknown,
                },
                key: const Key('scam'),
                style: Look.body.copyWith(color: Look.amberText, height: 1.35),
              ),
            ),
          ],
        ),
      );
}

/// Turns permanent access on and off. The password exists on screen only while this is open.
class PermanentAccessView extends StatefulWidget {
  const PermanentAccessView({
    super.key,
    required this.state,
    required this.needsInstall,
    required this.onMac,
    required this.makePassword,
    required this.turnOff,
    required this.onInstall,
    required this.onCopy,
    required this.onClose,
    required this.pressedHere,
  });

  /// See [SupportHomeView.pressedHere].
  final Future<bool> Function() pressedHere;
  final Permanent state;
  final bool needsInstall;

  /// On a Mac the person installs by dragging, so there is no button for it.
  final bool onMac;

  /// Makes and stores a new password; empty when that failed.
  final Future<String> Function() makePassword;
  final Future<bool> Function() turnOff;
  final VoidCallback onInstall;
  final void Function(String text) onCopy;
  final VoidCallback onClose;

  @override
  State<PermanentAccessView> createState() => _PermanentAccessViewState();
}

class _PermanentAccessViewState extends State<PermanentAccessView> {
  late var _on = widget.state == Permanent.on;
  late var _unknown = !_on && widget.state != Permanent.off;
  var _password = '';
  var _busy = false;
  var _turningOff = false;
  var _failed = false;
  var _copied = false;

  Future<void> _guarded(Future<void> Function() action) async {
    setState(() => _busy = true);
    var here = false;
    try {
      here = await widget.pressedHere();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (here && mounted) await action();
  }

  Future<void> _run(Future<bool> Function() work) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    var ok = false;
    try {
      ok = await work();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = !ok;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.permanent, style: Look.title),
        const SizedBox(height: 10),
        if (_password.isNotEmpty) ...[
          Text(words.permanentOnce),
          const SizedBox(height: 10),
          Panel(
            color: Look.tint,
            child: SelectableText(
              _password,
              key: const Key('permanent-password'),
              textAlign: TextAlign.center,
              style: Look.title.copyWith(
                letterSpacing: 2,
                fontFeatures: Look.plainLetters,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            key: const Key('permanent-copy'),
            onPressed: _busy
                ? null
                : () => _guarded(() async {
                      widget.onCopy(_password);
                      setState(() => _copied = true);
                    }),
            icon: Icon(_copied ? Icons.check : Icons.copy, size: 17),
            label: Text(_copied ? words.copied : words.copyPassword),
          ),
          TextButton(onPressed: widget.onClose, child: Text(words.done)),
        ] else ...[
          Text(words.permanentExplained),
          const SizedBox(height: 10),
          if (_on || _unknown) ...[
            Row(
              children: [
                Icon(
                  _on ? Icons.check_circle : Icons.help_outline,
                  color: _on ? Look.green : Look.amberText,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _on ? words.permanentIsOn : words.permanentUnknown,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('permanent-off'),
              onPressed: _turningOff
                  ? null
                  : () => _run(() async {
                        _turningOff = true;
                        final ok = await widget
                            .turnOff()
                            .whenComplete(() => _turningOff = false);
                        if (ok) _on = _unknown = false;
                        return ok;
                      }),
              child: Text(words.permanentOff),
            ),
          ] else if (widget.needsInstall) ...[
            Text(
              widget.onMac ? words.permanentInstallMac : words.permanentInstall,
            ),
            if (!widget.onMac) ...[
              const SizedBox(height: 12),
              ElevatedButton(
                key: const Key('install'),
                onPressed: _busy
                    ? null
                    : () => _guarded(() async => widget.onInstall()),
                child: Text(words.install),
              ),
            ],
          ] else ...[
            Text(words.permanentHow),
            const SizedBox(height: 12),
            ElevatedButton(
              key: const Key('permanent-make'),
              onPressed: _busy
                  ? null
                  : () => _guarded(
                        () => _run(() async {
                          _password = await widget.makePassword();
                          if (_password.isNotEmpty) _on = true;
                          return _password.isNotEmpty;
                        }),
                      ),
              child: Text(words.permanentMake),
            ),
          ],
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _on || _unknown ? words.permanentOffFailed : words.failed,
                style: Look.body.copyWith(color: Look.red),
              ),
            ),
          TextButton(onPressed: widget.onClose, child: Text(words.close)),
        ],
      ],
    );
  }
}
