import 'package:flutter/material.dart';

import 'links.dart';
import 'look.dart';
import 'quality.dart';
import 'words.dart';

class RecentComputer {
  const RecentComputer({
    required this.id,
    required this.name,
    required this.online,
  });

  final String id;

  /// Empty when unknown.
  final String name;
  final bool online;
}

class TeamHomeView extends StatefulWidget {
  const TeamHomeView({
    super.key,
    required this.recent,
    required this.quality,
    required this.staffName,
    required this.hindi,
    required this.updateReady,
    required this.needsPermission,
    required this.onConnect,
    required this.onFiles,
    required this.onForget,
    required this.onQuality,
    required this.onStaffName,
    required this.onLanguage,
    required this.onFixPermission,
    required this.onAbout,
    required this.onUpdate,
  });

  final List<RecentComputer> recent;
  final Quality quality;
  final String staffName;
  final bool hindi;
  final bool updateReady;
  final bool needsPermission;

  /// Always called with a checked, digits-only ID.
  final void Function(String id) onConnect;
  final void Function(String id) onFiles;
  final void Function(String id) onForget;
  final ValueChanged<Quality> onQuality;
  final ValueChanged<String> onStaffName;
  final ValueChanged<bool> onLanguage;
  final VoidCallback onFixPermission;
  final VoidCallback onAbout;
  final VoidCallback onUpdate;

  @override
  State<TeamHomeView> createState() => _TeamHomeViewState();
}

class _TeamHomeViewState extends State<TeamHomeView> {
  final _id = TextEditingController();
  late final _staffName = TextEditingController(text: widget.staffName);
  var _wrong = false;

  @override
  void dispose() {
    _id.dispose();
    _staffName.dispose();
    super.dispose();
  }

  void _connect() {
    final id = typedComputerId(_id.text);
    setState(() => _wrong = id == null);
    if (id != null) widget.onConnect(id);
  }

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Logo(under: 'Team'),
                  LanguageSwitch(
                    hindi: widget.hindi,
                    onChanged: widget.onLanguage,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.updateReady)
                _notice(words.update, words.download, widget.onUpdate),
              if (widget.needsPermission)
                _notice(words.macKeysWhy, words.showMe, widget.onFixPermission),
              Panel(child: _connectPanel(words)),
              const SizedBox(height: 16),
              Text(words.recent, style: Look.title.copyWith(fontSize: 16)),
              const SizedBox(height: 8),
              Expanded(
                child: widget.recent.isEmpty
                    ? Text(words.noRecent, style: Look.small)
                    : ListView.builder(
                        itemCount: widget.recent.length,
                        itemBuilder: (_, i) =>
                            _computer(words, widget.recent[i]),
                      ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('staff-name'),
                      controller: _staffName,
                      maxLength: 60,
                      onChanged: (name) => widget.onStaffName(name.trim()),
                      decoration: InputDecoration(
                        labelText: words.staffName,
                        counterText: '',
                        labelStyle: Look.small,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: widget.onAbout,
                    child: Text(words.about),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notice(String text, String button, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Panel(
          color: Look.amberTint,
          child: Row(
            children: [
              Expanded(
                child: Text(text,
                    style: Look.body.copyWith(color: Look.amberText)),
              ),
              TextButton(onPressed: onPressed, child: Text(button)),
            ],
          ),
        ),
      );

  Widget _connectPanel(Words words) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(words.connectTitle, style: Look.title),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('connect-id'),
                  controller: _id,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: (_) => _connect(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Look.heading,
                  ),
                  decoration: InputDecoration(
                    hintText: words.idHint,
                    hintStyle: const TextStyle(
                      fontSize: 15,
                      color: Look.muted,
                      fontWeight: FontWeight.w400,
                    ),
                    errorText: _wrong ? words.notAnId : null,
                    errorMaxLines: 2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton(
                key: const Key('connect'),
                onPressed: _connect,
                child: Text(words.connect),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _choice(Quality.smooth, words.smooth, words.smoothWhy),
              const SizedBox(width: 8),
              _choice(Quality.balanced, words.balanced, words.balancedWhy),
              const SizedBox(width: 8),
              _choice(Quality.sharp, words.sharp, words.sharpWhy),
            ],
          ),
        ],
      );

  Widget _choice(Quality quality, String name, String why) {
    final on = widget.quality == quality;
    return Expanded(
      child: Semantics(
        button: true,
        selected: on,
        child: InkWell(
          key: Key('quality-${quality.name}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => widget.onQuality(quality),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: on ? Look.tint : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: on ? Look.blue : Look.line,
                width: on ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Look.body.copyWith(
                    fontWeight: FontWeight.w700,
                    color: on ? Look.blueHover : Look.heading,
                  ),
                ),
                Text(
                  why,
                  style: Look.small,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _computer(Words words, RecentComputer computer) => Container(
        key: Key('recent-${computer.id}'),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Look.line)),
        ),
        child: Row(
          children: [
            Tooltip(
              message: computer.online ? words.online : words.notOnline,
              child: Dot(computer.online ? Look.green : Look.line),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    computer.name.isEmpty
                        ? Look.grouped(computer.id)
                        : computer.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Look.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: Look.heading,
                    ),
                  ),
                  if (computer.name.isNotEmpty)
                    Text(Look.grouped(computer.id), style: Look.small),
                ],
              ),
            ),
            IconButton(
              tooltip: words.forget,
              color: Look.muted,
              onPressed: () => widget.onForget(computer.id),
              icon: const Icon(Icons.close, size: 18),
            ),
            TextButton(
              onPressed: () => widget.onFiles(computer.id),
              child: Text(words.files),
            ),
            OutlinedButton(
              onPressed: () => widget.onConnect(computer.id),
              child: Text(words.connect),
            ),
          ],
        ),
      );
}

/// Shown for every link, so that a web page can never start a connection by itself.
class AskToConnectView extends StatelessWidget {
  const AskToConnectView({super.key, required this.id, required this.onAnswer});

  final String id;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(words.askConnect(Look.grouped(id)), style: Look.title),
        const SizedBox(height: 8),
        Text(words.askConnectMore),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => onAnswer(false),
                child: Text(words.cancel),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton(
                key: const Key('ask-connect'),
                onPressed: () => onAnswer(true),
                child: Text(words.connect),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
