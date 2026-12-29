#!/usr/bin/env python3
"""Gives the build tree the names of one DeskInvolve app, so it sits beside RustDesk and beside
the other DeskInvolve app.

    DESKINVOLVE_FLAVOUR=support python3 deskinvolve/identity.py [--root <build tree>]

The changes are for the build only: never commit them. Upstream's files stay as they are in the
repository, so its updates merge easily. Every text to replace must be found exactly as often as
written below; if upstream changes a file, this stops instead of shipping a wrong name.
"""

import argparse
import os
import shutil
import sys
from pathlib import Path

# The same names as in libs/hbb_common/src/brand.rs.
APPS = {
    "support": {"name": "DeskInvolveSupport", "display": "DeskInvolve Support"},
    "team": {"name": "DeskInvolve", "display": "DeskInvolve"},
}
PUBLISHER = "Webinvolve"
ORG = "com.webinvolve"

URL_TYPES = """	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>CFBundleURLIconFile</key>
			<string></string>
			<key>CFBundleURLName</key>
			<string>com.carriez.rustdesk</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>rustdesk</string>
			</array>
		</dict>
	</array>
"""


def flavour():
    value = os.environ.get("DESKINVOLVE_FLAVOUR", "")
    if value not in APPS:
        sys.exit("Set DESKINVOLVE_FLAVOUR to support or team.")
    return value


def app_name():
    return APPS[flavour()]["name"]


def replacements(which):
    name = APPS[which]["name"]
    display = APPS[which]["display"]
    bundle_id = f"{ORG}.{name.lower()}"
    owner = "Copyright © 2026 Purslane Tech Pte. Ltd. All rights reserved."
    # Our changes are ours; upstream's notice stays.
    owners = "Copyright © 2026 Webinvolve. Based on RustDesk, copyright © 2026 Purslane Tech Pte. Ltd."
    winres = [
        (f'LegalCopyright = "{owner}"', f'LegalCopyright = "{owners}"', 1),
        ('ProductName = "RustDesk"', f'ProductName = "{display}"', 1),
        ('FileDescription = "RustDesk Remote Desktop"', f'FileDescription = "{display}"', 1),
        ('OriginalFilename = "rustdesk.exe"', f'OriginalFilename = "{name}.exe"', 1),
    ]
    # The Support app has no links at all; the Team app opens deskinvolve:// links.
    url_types = (
        URL_TYPES.replace("com.carriez.rustdesk", bundle_id).replace(
            "<string>rustdesk</string>", "<string>deskinvolve</string>")
        if which == "team"
        else ""
    )
    return {
        "Cargo.toml": winres + [
            ('name = "RustDesk"', f'name = "{name}"', 1),
            ('identifier = "com.carriez.rustdesk"', f'identifier = "{bundle_id}"', 1),
        ],
        "libs/portable/Cargo.toml": winres,
        "libs/portable/src/main.rs": [
            ('const APP_PREFIX: &str = "rustdesk";', f'const APP_PREFIX: &str = "{name.lower()}";', 1),
        ],
        "flutter/macos/Runner/Configs/AppInfo.xcconfig": [
            ("PRODUCT_NAME = RustDesk", f"PRODUCT_NAME = {name}", 1),
            ("PRODUCT_BUNDLE_IDENTIFIER = com.carriez.flutterHbb",
             f"PRODUCT_BUNDLE_IDENTIFIER = {bundle_id}", 1),
            (f"PRODUCT_COPYRIGHT = {owner}", f"PRODUCT_COPYRIGHT = {owners}", 1),
        ],
        "flutter/macos/Runner/Info.plist": [
            (URL_TYPES, url_types, 1),
            ("	<key>CFBundleName</key>\n",
             f"	<key>CFBundleDisplayName</key>\n	<string>{display}</string>\n"
             "	<key>CFBundleName</key>\n", 1),
        ],
        "flutter/macos/Runner.xcodeproj/project.pbxproj": [
            ("RustDesk.app", f"{name}.app", 4),
            ("PRODUCT_BUNDLE_IDENTIFIER = com.carriez.rustdesk;",
             f"PRODUCT_BUNDLE_IDENTIFIER = {bundle_id};", 3),
        ],
        "flutter/macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme": [
            ('BuildableName = "RustDesk.app"', f'BuildableName = "{name}.app"', 4),
        ],
        "flutter/macos/Runner/Base.lproj/MainMenu.xib": [
            ('customModule="RustDesk"', f'customModule="{name}"', 2),
        ],
        "flutter/windows/CMakeLists.txt": [
            ('set(BINARY_NAME "rustdesk")', f'set(BINARY_NAME "{name}")', 1),
        ],
        "flutter/windows/runner/main.cpp": [
            ('std::wstring app_name = L"RustDesk";', f'std::wstring app_name = L"{name}";', 1),
        ],
        "flutter/windows/runner/Runner.rc": [
            ('"CompanyName", "Purslane Tech Pte. Ltd."', f'"CompanyName", "{PUBLISHER}"', 1),
            ('"FileDescription", "RustDesk Remote Desktop"', f'"FileDescription", "{display}"', 1),
            ('"InternalName", "rustdesk"', f'"InternalName", "{name}"', 1),
            (f'"LegalCopyright", "{owner}"', f'"LegalCopyright", "{owners}"', 1),
            ('"OriginalFilename", "rustdesk.exe"', f'"OriginalFilename", "{name}.exe"', 1),
            ('"ProductName", "RustDesk"', f'"ProductName", "{display}"', 1),
        ],
    }


# In deskinvolve/icons/<flavour>/, made by deskinvolve/icons.py from one SVG.
ICONS = {
    "AppIcon.icns": ["flutter/macos/Runner/AppIcon.icns"],
    "icon.ico": ["res/icon.ico", "flutter/windows/runner/resources/app_icon.ico"],
    "icon.png": ["res/icon.png", "res/mac-icon.png"],
}

# Which app a tree was prepared for. Names of one app are never written over the other's.
MARKER = ".deskinvolve-identity"


def apply(root, which):
    marker = root / MARKER
    if marker.exists():
        done = marker.read_text().strip()
        if done != which:
            sys.exit(f"{root} was prepared for '{done}'. Use a clean checkout for '{which}'.")
        return
    changed = {}
    for file, pairs in replacements(which).items():
        text = (root / file).read_bytes().decode("utf-8")
        crlf = "\r\n" in text
        text = text.replace("\r\n", "\n")
        for old, new, count in pairs:
            found = text.count(old)
            if found != count:
                sys.exit(f"{file}: expected {count} times, found {found} times: {old!r}")
            text = text.replace(old, new)
        changed[file] = text.replace("\n", "\r\n") if crlf else text
    for file, text in changed.items():
        (root / file).write_bytes(text.encode("utf-8"))
    icons = Path(__file__).resolve().parent / "icons" / which
    for icon, targets in ICONS.items():
        for target in targets:
            shutil.copyfile(icons / icon, root / target)
    marker.write_text(which + "\n")
    print(f"Prepared {root} for {APPS[which]['display']}.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=Path(__file__).resolve().parent.parent, type=Path)
    apply(parser.parse_args().root, flavour())
