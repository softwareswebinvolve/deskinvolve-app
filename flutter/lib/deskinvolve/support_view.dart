import 'dart:io' show Platform;

import 'package:flutter/material.dart';

import 'home.dart' show PermanentLine;
import 'look.dart';
import 'mac_permissions.dart';
import 'words.dart';

/// How the one-click request is doing (`State` in `src/help_request.rs`).
enum Help { idle, sending, waiting, connecting, missed, ended, offline, busy }

/// Whether this computer can be reached, and if not, why.
enum Reach { ready, starting, noServer, paused, needsPermission, unreadable }

/// Why there is no password to read out.
enum NoPassword {
  /// Not known, or not for long.
  notYet,

  /// Somebody is connected. The password is hidden from them, and changed afterwards.
  connected,

  /// This computer is still connected to another one, and "Get help" waits for that.
  helping,

  /// It takes longer than it ever should.
  slow,

  /// The old app for getting help runs, so "Get help" does not open (`src/policy.rs`).
  oldApp,

  /// Whether it runs cannot be found out.
  notChecked,
}

/// After a session, or after giving help, the core gives no password for five seconds and a little
/// more (`QUIET` in `src/role_lock.rs`, `QUIET_AFTER_SESSION` in `src/policy.rs`). Before that time
/// is over there is nothing to say.
///
/// [oldApp] is the core's answer to `old-app`.
NoPassword noPasswordReason({
  required int sessions,
  required Duration without,
  required bool givesHelp,
  String oldApp = 'no',
}) {
  if (sessions > 0) return NoPassword.connected;
  if (oldApp != 'no') {
    return oldAppFound(oldApp) ? NoPassword.oldApp : NoPassword.notChecked;
  }
  if (without < const Duration(seconds: 8)) return NoPassword.notYet;
  if (givesHelp) return NoPassword.helping;
  return without < const Duration(seconds: 20)
      ? NoPassword.notYet
      : NoPassword.slow;
}

/// It really runs. The core's other sentence says that it could not be looked for.
bool oldAppFound(String answer) => answer.contains('DeskInvolveSupport');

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
    required this.permissions,
    this.noPassword = NoPassword.notYet,
    required this.permanent,
    required this.updateReady,
    required this.onHelp,
    required this.onCancelHelp,
    required this.onNewPassword,
    required this.onCopy,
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

  /// What the Mac allows, for [Reach.needsPermission]. Empty on Windows.
  final Map<MacPermission, bool> permissions;

  /// Only counts without a password.
  final NoPassword noPassword;
  final Permanent permanent;
  final bool updateReady;

  /// Called with the name typed in, which may be empty.
  final void Function(String name) onHelp;
  final VoidCallback onCancelHelp;
  final VoidCallback onNewPassword;
  final void Function(String text) onCopy;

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

  bool get _connected =>
      _password.isEmpty && widget.noPassword == NoPassword.connected;

  /// Why nobody can get in, instead of the ID and the password. Goes by itself.
  String? _blocked(Words words) => !_real || _password.isNotEmpty
      ? null
      : switch (widget.noPassword) {
          NoPassword.oldApp => words.oldApp(mac: Platform.isMacOS, here: true),
          NoPassword.notChecked => words.cannotCheck,
          _ => null,
        };

  /// Never without a password, unless it is hidden from somebody who is connected.
  bool get _ready =>
      widget.reach == Reach.ready &&
      _id.isNotEmpty &&
      (_password.isNotEmpty || _connected);

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    final blocked = _blocked(words);
    // The way to help must be in view on small screens too.
    final small = MediaQuery.sizeOf(context).height < 540;
    final gap = small ? 8.0 : 14.0;
    final content = Center(
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(20, small ? 2 : 8, 20, 8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.reach == Reach.needsPermission) ...[
                _macFirst(words),
                SizedBox(height: gap),
              ],
              if (blocked != null)
                Sheet(
                  child: Text(
                    blocked,
                    key: const Key('blocked'),
                    style: Look.body.copyWith(color: Look.heading),
                  ),
                )
              else
                _known(words, small),
              SizedBox(height: gap),
              // It cannot work yet, and one thing at a time is enough.
              if (widget.reach != Reach.needsPermission && blocked == null) ...[
                _webinvolve(words, small),
                SizedBox(height: gap / 2),
              ],
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Visibility(
                    visible: widget.permanent == Permanent.off,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: TextButton.icon(
                      key: const Key('permanent-allow'),
                      onPressed: widget.onPermanent,
                      icon: const Icon(
                        Icons.lock_clock_outlined,
                        size: 17,
                        color: Look.blue,
                      ),
                      label: Text(words.permanent),
                    ),
                  ),
                  TextButton(
                    onPressed: widget.onAbout,
                    child: Text(words.about),
                  ),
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
        ),
      ),
    );
    final permanent = PermanentLine.of(
      widget.permanent,
      words,
      onChange: widget.onPermanent,
    );
    return Column(
      children: [
        Expanded(
          // When not everything fits, a bar that stays says so.
          child: ScrollConfiguration(
            behavior:
                ScrollConfiguration.of(context).copyWith(scrollbars: false),
            child: Scrollbar(
              controller: _scroll,
              thumbVisibility: true,
              child: content,
            ),
          ),
        ),
        if (permanent != null) permanent,
      ],
    );
  }

  bool _missing(MacPermission permission) =>
      widget.permissions[permission] == false;

  /// Only on a Mac, and only here: the other side needs neither.
  Widget _macFirst(Words words) => Sheet(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              words.needsPermission(
                screen: _missing(MacPermission.screen),
                control: _missing(MacPermission.control),
              ),
              style: Look.title,
            ),
            const SizedBox(height: 6),
            Text(
              words.needsPermissionMore(
                screen: _missing(MacPermission.screen),
                control: _missing(MacPermission.control),
              ),
              key: const Key('mac-first'),
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              key: const Key('allow'),
              onPressed: () => _guarded(widget.onFix),
              child: Text(words.showMe),
            ),
          ],
        ),
      );

  /// One line when all is well. Otherwise the reason and, if there is one, the only thing to do.
  Widget _reach(Words words) {
    final String text;
    var color = Look.red;
    switch (widget.reach) {
      case Reach.ready:
        text = _connected
            ? words.connected
            : _ready
                ? words.ready
                : words.starting;
        color = _connected || _ready ? Look.green : Look.muted;
        break;
      case Reach.needsPermission:
        text = words.notYet;
        color = Look.muted;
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

  /// First way: someone the person knows. Works without Webinvolve and never names it.
  Widget _known(Words words, bool small) {
    final hasPassword = _password.isNotEmpty;
    final color = _ready ? Look.heading : Look.muted;
    final note = !_real || widget.reach == Reach.needsPermission
        ? null
        : _connected
            ? words.passwordLater
            : _ready
                ? words.idIsEnough
                : widget.reach != Reach.ready
                    ? words.notYet
                    : switch (widget.noPassword) {
                        NoPassword.helping => words.endHelpFirst,
                        NoPassword.slow => words.slow,
                        _ => null,
                      };
    return Sheet(
      padding: EdgeInsets.symmetric(horizontal: 22, vertical: small ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _reach(words),
          SizedBox(height: small ? 8 : 14),
          Text(words.knownTitle, style: Look.title.copyWith(fontSize: 17)),
          SizedBox(height: small ? 8 : 14),
          Text(words.id, style: Look.label),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SelectableText(
              _id.isEmpty ? '…' : Look.grouped(_id),
              key: const Key('id'),
              maxLines: 1,
              style: TextStyle(
                fontSize: small ? 38 : 44,
                height: 1.2,
                letterSpacing: 0.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          SizedBox(height: small ? 2 : 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            children: [
              Text(words.password, style: Look.label),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SelectableText(
                    hasPassword ? _password : '…',
                    key: const Key('password'),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 18,
                      height: 1.2,
                      letterSpacing: 2,
                      fontFeatures: Look.plainLetters,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  IconButton(
                    tooltip: words.newPassword,
                    color: Look.blue,
                    iconSize: 20,
                    key: const Key('new-password'),
                    onPressed: hasPassword
                        ? () => _guarded(widget.onNewPassword)
                        : null,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: small ? 4 : 10),
          ElevatedButton.icon(
            key: const Key('copy'),
            onPressed: _ready && hasPassword
                ? () => _guarded(() => _copy(words))
                : null,
            icon: Icon(_copied ? Icons.check : Icons.copy, size: 17),
            label: Text(_copied ? words.copied : words.copy),
          ),
          if (note != null) ...[
            SizedBox(height: small ? 8 : 12),
            Text(note, key: const Key('known-note'), style: Look.label),
          ],
        ],
      ),
    );
  }

  /// Second way: one click puts this computer on Webinvolve's waiting list.
  Widget _webinvolve(Words words, bool small) {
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
    final button = OutlinedButton(
      key: const Key('get-help'),
      onPressed: _ready
          ? () => _guarded(() => widget.onHelp(_name.text.trim()))
          : null,
      child: Text(
        problem == null || !_ready ? words.getHelp : words.askAgain,
        textAlign: TextAlign.center,
      ),
    );
    return LayoutBuilder(
      builder: (context, space) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final beside = space.maxWidth >= 420 * scale;
        final name = TextField(
          controller: _name,
          enabled: _ready,
          maxLength: 60,
          decoration: InputDecoration(
            hintText: words.yourName,
            counterText: '',
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (problem != null)
              Text(
                problem,
                key: const Key('help-problem'),
                style: Look.body.copyWith(color: Look.heading),
              )
            else if (beside || !small)
              Text(words.nobodyThere, style: Look.label),
            const SizedBox(height: 6),
            if (problem != null)
              button
            else if (beside)
              Row(
                children: [
                  Expanded(child: name),
                  const SizedBox(width: 10),
                  button,
                ],
              )
            else ...[
              name,
              const SizedBox(height: 8),
              button,
            ],
          ],
        );
      },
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
    required this.mayTurnOff,
    this.connected = false,
  });

  /// Somebody is connected. Then it can only be turned off, as in the core (`src/ipc.rs`): they
  /// must not see a new password.
  final bool connected;

  /// See [SupportHomeView.pressedHere].
  final Future<bool> Function() pressedHere;

  /// False only when a caller has just clicked. Without an answer the person here can turn it off.
  final Future<bool> Function() mayTurnOff;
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

  Future<void> _turnOff() async {
    setState(() => _turningOff = true);
    try {
      if (!await widget.mayTurnOff() || !mounted) return;
      await _run(() async {
        final ok = await widget.turnOff();
        if (ok) _on = _unknown = false;
        return ok;
      });
    } finally {
      _turningOff = false;
      if (mounted) setState(() {});
    }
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
              onPressed: _turningOff ? null : _turnOff,
              child: Text(words.permanentOff),
            ),
          ] else if (widget.connected) ...[
            Text(words.permanentBusy, key: const Key('permanent-busy')),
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
