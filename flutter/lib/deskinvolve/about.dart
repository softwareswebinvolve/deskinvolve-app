import 'package:flutter/material.dart';

import 'look.dart';
import 'words.dart';

/// Facts compiled into the app (`deskinvolve-info` in `src/flutter_ffi.rs`).
class AppInfo {
  const AppInfo({
    required this.name,
    required this.version,
    required this.basedOn,
    required this.website,
    required this.source,
  });

  AppInfo.fromJson(Map<String, dynamic> json)
      : name = json['name'],
        version = json['version'],
        basedOn = json['basedOn'],
        website = json['website'],
        source = json['source'];

  final String name;
  final String version;
  final String basedOn;
  final String website;

  /// The exact commit this app was built from.
  final String source;

  /// What the Flutter part was built from, when the build says so. Packaging looks for it.
  static const windowCommit = String.fromEnvironment('DESKINVOLVE_COMMIT');

  /// The two parts of the app must come from the same source.
  String get mixed => mixedWith(windowCommit);
  String mixedWith(String commit) =>
      source.endsWith('/$commit') || commit.isEmpty ? '' : ' (window: $commit)';

  /// Goes out with the source code, next to every version.
  String get licence => '${source.replaceFirst('/tree/', '/blob/')}/LICENCE';
}

class AboutView extends StatelessWidget {
  const AboutView({super.key, required this.info, required this.open});

  final AppInfo info;
  final void Function(String url) open;

  @override
  Widget build(BuildContext context) {
    final words = Words.of(context);
    Widget link(String label, String url) => Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => open(url),
            child: Text(label),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Logo(),
        const SizedBox(height: 14),
        SelectableText(
          '${info.name}  ·  ${words.version} ${info.version}${info.mixed}',
          style: Look.title.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 10),
        Text(words.basedOn(info.basedOn)),
        Text(words.licence),
        const SizedBox(height: 10),
        const Text(
          'Copyright © Webinvolve (changes)\n'
          'Copyright © Purslane Tech Pte. Ltd. and the RustDesk contributors',
          style: Look.small,
        ),
        const SizedBox(height: 10),
        SelectableText(words.callUs),
        link(words.source, info.source),
        link(words.readLicence, info.licence),
        link(words.website, info.website),
      ],
    );
  }
}
