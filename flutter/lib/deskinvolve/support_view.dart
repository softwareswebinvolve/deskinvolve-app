import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

/// How the one-click request is doing (`State` in `src/help_request.rs`).
enum Help { idle, sending, waiting, connecting, ended, offline, busy }

/// Whether this computer can be reached, and if not, why.
enum Reach { ready, starting, noServer, paused, needsPermission }

class SupportHomeView extends StatefulWidget {
  const SupportHomeView({
    super.key,
    required this.id,
    required this.password,
    required this.help,
    required this.reach,
    required this.hindi,
    required this.permanentOn,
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
  });

  /// Empty until the computer has one.
  final String id;

  /// Empty when there is none, for example while the app is turned off.
  final String password;
  final Help help;
  final Reach reach;
  final bool hindi;
  final bool permanentOn;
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
  var _copied = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _copy(Words words) async {
    widget.onCopy(words.copyText(Look.grouped(widget.id), widget.password));
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Logo(height: 36, under: 'Support'),
              LanguageSwitch(hindi: widget.hindi, onChanged: widget.onLanguage),
            ],
          ),
          const SizedBox(height: 14),
          _help(words),
          const SizedBox(height: 12),
          _reach(words),
          const SizedBox(height: 12),
          _readOut(words),
          const SizedBox(height: 12),
          _scam(words),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: widget.onPermanent,
                icon: Icon(
                  widget.permanentOn
                      ? Icons.check_circle
                      : Icons.lock_clock_outlined,
                  size: 17,
                  color: widget.permanentOn ? Look.green : Look.blue,
                ),
                label: Text(words.permanent),
              ),
              TextButton(onPressed: widget.onAbout, child: Text(words.about)),
            ],
          ),
          if (widget.updateReady)
            Row(
              children: [
                Expanded(child: Text(words.update)),
                TextButton(
                  onPressed: widget.onUpdate,
                  child: Text(words.download),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _help(Words words) {
    switch (widget.help) {
      case Help.sending:
        return _progress(words, words.sending, null);
      case Help.waiting:
        return _progress(words, words.waiting, words.waitingMore);
      case Help.connecting:
        return _progress(words, words.connecting, words.connectingMore);
      default:
    }
    final problem = widget.help == Help.offline
        ? words.offline
        : widget.help == Help.busy
            ? words.busy
            : widget.help == Help.ended
                ? words.ended
                : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton(
          key: const Key('get-help'),
          style: ButtonStyle(
            minimumSize: WidgetStateProperty.all(const Size(0, 64)),
            textStyle: WidgetStateProperty.all(
              const TextStyle(
                fontFamily: Look.font,
                fontFamilyFallback: Look.fallback,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          onPressed:
              widget.id.isEmpty ? null : () => widget.onHelp(_name.text.trim()),
          child: Text(words.getHelp, textAlign: TextAlign.center),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _name,
          maxLength: 60,
          decoration: InputDecoration(
            hintText: words.yourName,
            counterText: '',
          ),
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              problem,
              key: const Key('help-problem'),
              style: Look.body.copyWith(color: Look.red),
            ),
          ),
      ],
    );
  }

  Widget _progress(Words words, String title, String? more) => Panel(
        color: Look.tint,
        child: Column(
          children: [
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(height: 10),
            Text(title, style: Look.title, textAlign: TextAlign.center),
            if (more != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(more, textAlign: TextAlign.center),
              ),
            TextButton(
                onPressed: widget.onCancelHelp, child: Text(words.cancel)),
          ],
        ),
      );

  Widget _reach(Words words) {
    final String text;
    var color = Look.red;
    String? fix;
    switch (widget.reach) {
      case Reach.ready:
        text = words.ready;
        color = Look.green;
        break;
      case Reach.starting:
        text = words.starting;
        color = Look.muted;
        break;
      case Reach.noServer:
        text = words.noServer;
        break;
      case Reach.paused:
        text = words.paused;
        fix = words.turnOn;
        break;
      case Reach.needsPermission:
        text = words.needsPermission;
        fix = words.showMe;
        break;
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
        if (fix != null) TextButton(onPressed: widget.onFix, child: Text(fix)),
      ],
    );
  }

  Widget _readOut(Words words) {
    final hasPassword = widget.password.isNotEmpty;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(words.readOut, style: Look.small),
          const SizedBox(height: 8),
          Text(words.id, style: Look.small),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SelectableText(
              widget.id.isEmpty ? '…' : Look.grouped(widget.id),
              key: const Key('id'),
              maxLines: 1,
              style: const TextStyle(
                fontSize: 30,
                height: 1.25,
                letterSpacing: 0.5,
                fontWeight: FontWeight.w700,
                color: Look.heading,
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(words.password, style: Look.small),
                    SelectableText(
                      hasPassword ? widget.password : '…',
                      key: const Key('password'),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 3,
                        fontFeatures: Look.plainLetters,
                        fontWeight: FontWeight.w600,
                        color: Look.heading,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: words.newPassword,
                color: Look.blue,
                onPressed: hasPassword ? widget.onNewPassword : null,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            key: const Key('copy'),
            onPressed:
                widget.id.isNotEmpty && hasPassword ? () => _copy(words) : null,
            icon: Icon(_copied ? Icons.check : Icons.copy, size: 17),
            label: Text(_copied ? words.copied : words.copy),
          ),
        ],
      ),
    );
  }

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
                words.scam,
                key: const Key('scam'),
                style: Look.small.copyWith(color: Look.amberText),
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
    required this.isOn,
    required this.needsInstall,
    required this.makePassword,
    required this.turnOff,
    required this.onInstall,
    required this.onCopy,
    required this.onClose,
  });

  final bool isOn;
  final bool needsInstall;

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
  late var _on = widget.isOn;
  var _password = '';
  var _busy = false;
  var _failed = false;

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
          ElevatedButton(
            onPressed: () => widget.onCopy(_password),
            child: Text(words.copyPassword),
          ),
          TextButton(onPressed: widget.onClose, child: Text(words.done)),
        ] else ...[
          Text(words.permanentExplained),
          const SizedBox(height: 10),
          if (_on) ...[
            Row(
              children: [
                const Icon(Icons.check_circle, color: Look.green, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(words.permanentOn)),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('permanent-off'),
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                        final ok = await widget.turnOff();
                        if (ok) _on = false;
                        return ok;
                      }),
              child: Text(words.permanentOff),
            ),
          ] else if (widget.needsInstall) ...[
            Text(words.permanentInstall),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: widget.onInstall,
              child: Text(words.install),
            ),
          ] else ...[
            Text(words.permanentHow),
            const SizedBox(height: 12),
            ElevatedButton(
              key: const Key('permanent-make'),
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                        _password = await widget.makePassword();
                        if (_password.isNotEmpty) _on = true;
                        return _password.isNotEmpty;
                      }),
              child: Text(words.permanentMake),
            ),
          ],
          if (_failed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                words.failed,
                style: Look.body.copyWith(color: Look.red),
              ),
            ),
          TextButton(onPressed: widget.onClose, child: Text(words.close)),
        ],
      ],
    );
  }
}
