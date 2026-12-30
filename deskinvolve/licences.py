#!/usr/bin/env python3
"""Writes the licence texts of everything that is bundled in one built app into one file.

  licences.py <built Mac .app or Windows Release folder> --flutter-dir <flutter folder it was built in>
              --out <file>

Run it after the build, on the computer that built the app, with the same CARGO_HOME, PUB_CACHE and
VCPKG_ROOT. It needs Python 3.11 or newer. It reads only what is already there and the app itself; it downloads nothing. A library
without a licence text is an error: nothing is written and the exit code is 1.

Where a library ships no text, deskinvolve/licence-texts/ holds it: <name>-<version>.txt is the file
of the library's own repository (see SOURCES.txt there). A library that declares Apache-2.0, MPL-2.0,
BSL-1.0 or MIT and has no file anywhere gets the standard text, with the authors it names. One that
declares nothing passes only if EXCEPTIONS.json names it at exactly that commit, after a review.
CITED.json lists code in our own folders that its comments say comes from another project."""
import argparse
import gzip
import json
import os
import re
import subprocess
import sys
from pathlib import Path

if sys.version_info < (3, 11):
    sys.exit(f"licences.py needs Python 3.11 or newer; this is Python {sys.version.split()[0]}.")
import tomllib

ROOT = Path(__file__).resolve().parent.parent
TEXTS = ROOT / "deskinvolve" / "licence-texts"
# The features of the released builds: release-commit.sh (Mac) and build.py --hwcodec --vram (Windows).
MAC_FEATURES = "flutter,hwcodec,unix-file-copy-paste,screencapturekit"
WINDOWS_FEATURES = "flutter,hwcodec,vram"
# The folders of the program itself. Any other folder needs a licence like a library from outside.
OURS = {"base", "clipboard", "hbb_common", "libxdo-sys", "remote_printer", "rustdesk-portable-packer",
        "virtual_display", "dylib_virtual_display"}
# Fonts of the app's own icons, part of RustDesk's source tree.
OWN_FONTS = {"GestureIcons", "Tabbar", "PeerSearchbar", "AddressBook", "DeviceGroup", "More"}

LICENCE_NAME = re.compile(r"^(licen[cs]e|copying|unlicense|notice|copyright|patents)", re.I)
CODE = {".rs", ".c", ".cc", ".cpp", ".h", ".hpp", ".py", ".js", ".ts", ".dart", ".sh", ".toml", ".json", ".yml"}
SKIP = {".git", "target", "tests", "test", "benches", "examples", "node_modules"}
PHRASES = (
    "permission is hereby granted", "apache license", "redistribution and use", "mozilla public license",
    "boost software license", "general public license", "permission to use, copy, modify",
    "free and unencumbered software", "creative commons", "this software is provided 'as-is'",
    "unicode license", "open font license", "community data license agreement",
)

errors = []
entries = []  # (component, text)


def add(component, text):
    entry = (component, text.replace("\r\n", "\n").strip())
    if entry not in entries:
        entries.append(entry)


def read(path):
    return Path(path).read_text(encoding="utf-8", errors="replace")


def is_licence(text):
    plain = " ".join(text.lower().split()).replace("‘", "'").replace("’", "'")
    return any(p in plain for p in PHRASES)


def licence_files(folder):
    """Every licence file in a source folder, also those of libraries it carries inside."""
    found = []
    for here, folders, files in os.walk(folder):
        folders[:] = sorted(f for f in folders if f not in SKIP)
        found += [Path(here) / f for f in sorted(files)
                  if LICENCE_NAME.match(f) and Path(f).suffix.lower() not in CODE]
    return found


def top_files(folder):
    return [f for f in sorted(folder.iterdir())
            if f.is_file() and LICENCE_NAME.match(f.name) and f.suffix.lower() not in CODE]


def repository_files(folder):
    """The licence files above a package that has none of its own, up to the top of its git checkout."""
    files = []
    for parent in Path(folder).parents:
        files += top_files(parent)
        if (parent / ".git").exists():
            return files
    return []


def comment_header(path):
    """The comment at the top of a source file, without the comment marks."""
    lines = []
    for line in read(path).lstrip("﻿").splitlines():
        s = line.strip()
        if s.startswith(("//", "/*", "*")) or (lines and not s and lines[-1]):
            lines.append(re.sub(r"^(//[/!]?|/\*+|\*+/?) ?", "", s).removesuffix("*/").rstrip())
        elif s:
            break
    return "\n".join(lines).strip()


def run(*command, cwd=ROOT):
    done = subprocess.run(command, cwd=cwd, capture_output=True, encoding="utf-8")
    if done.returncode:
        sys.exit(f"{' '.join(command)} failed:\n{done.stderr[-2000:]}")
    return done.stdout


# --- Rust ---

def source_folder(name, version, source, where):
    """Where cargo keeps the sources of a package that it built from."""
    cargo = Path(os.environ.get("CARGO_HOME") or Path.home() / ".cargo")
    if source.startswith("registry+"):
        found = list(cargo.glob(f"registry/src/*/{name}-{version}/Cargo.toml"))
    elif source.startswith("git+"):
        address, _, commit = source[4:].partition("#")
        repository = address.split("?")[0].rstrip("/").split("/")[-1].removesuffix(".git")
        # Cargo may write the name of a GitHub repository in small letters.
        checkouts = [c for c in cargo.glob("git/checkouts/*")
                     if c.name.lower().rpartition("-")[0] == repository.lower()]
        found = [f for c in checkouts for f in c.glob(f"{commit[:7]}/**/Cargo.toml")
                 if tomllib.loads(read(f)).get("package", {}).get("name") == name]
    else:
        found = [Path(where) / "Cargo.toml"]
    return found[0].parent if found and found[0].is_file() else None


def authors_of(manifest):
    """The package's authors, also where its workspace names them."""
    authors = tomllib.loads(read(manifest)).get("package", {}).get("authors", [])
    if isinstance(authors, dict):
        authors = []
        for parent in manifest.parent.parents:
            if (parent / "Cargo.toml").is_file():
                workspace = tomllib.loads(read(parent / "Cargo.toml")).get("workspace")
                if workspace:
                    authors = workspace.get("package", {}).get("authors", [])
                    break
    return authors


def rust(targets, features, windows):
    """Everything from cargo tree: it needs only what a build fetched, unlike cargo metadata, which
    also wants the sources of test tools."""
    sources = {(p["name"], p["version"]): p.get("source") or ""
               for p in tomllib.loads(read(ROOT / "Cargo.lock"))["package"]}
    used = {}
    for target in targets:
        # What is linked into the programs: no build tools, test tools or macros.
        # Windows also packs the single-file program and the virtual display library.
        extra = [["-p", "rustdesk-portable-packer"], ["-p", "dylib_virtual_display"]] if windows else []
        for selection in [["--features", features], *extra]:
            tree = run("cargo", "tree", "--locked", "--offline", "--target", target, *selection,
                       "-e", "normal,no-proc-macro", "--prefix", "none", "-f", "{p}\t{l}\t{r}")
            for line in tree.splitlines():
                words = line.removesuffix(" (*)").split("\t")
                head = re.match(r"(\S+) v(\S+)(?: \(proc-macro\))?(?: \((.*)\))?$", words[0])
                if head:
                    used[(head[1], head[2])] = (head[3], words[1], words[2])
    for (name, version), (where, licence, repository) in sorted(used.items()):
        source = sources.get((name, version))
        folder = None if source is None else source_folder(name, version, source, where)
        if folder is None:
            errors.append(f"Rust {name} {version}: its sources were not found")
            continue
        manifest = folder / "Cargo.toml"
        named = tomllib.loads(read(manifest)).get("package", {}).get("license-file")
        crate({"name": name, "version": version, "license": licence, "repository": repository,
               "source": source or None, "manifest_path": str(manifest), "authors": authors_of(manifest),
               "license_file": named if isinstance(named, str) else None}, windows)
    sysroot = Path(run("rustc", "--print", "sysroot").strip()) / "share" / "doc" / "rust"
    for name in ("COPYRIGHT", "LICENSE-APACHE", "LICENSE-MIT"):
        if (sysroot / name).is_file():
            add("Rust standard library", read(sysroot / name))
        else:
            errors.append(f"Rust standard library: {sysroot / name} is missing")


def crate(package, windows):
    name, version = package["name"], package["version"]
    folder = Path(package["manifest_path"]).parent
    declared = (package.get("license") or "").replace("/", " OR ")
    # The program itself is under its own licence, LICENCE.
    if package["source"] is None and folder == ROOT:
        return
    component = f"{name} {version} (Rust, {declared or 'see text'})"
    files = licence_files(folder)
    if package.get("license_file"):
        files.append(folder / package["license_file"])
    own = [f for f in files if f.parent == folder or package.get("license_file")]
    if not any(is_licence(read(f)) for f in own) and (package["source"] or "").startswith("git"):
        own = repository_files(folder)
        files += own
    for f in files:
        add(component, read(f))
    if name == "hwcodec" and windows:
        hwcodec_externals(component, folder)
    local = package["source"] is None and folder.is_relative_to(ROOT)
    if local:
        cited_code(component, name, windows)
    if any(is_licence(read(f)) for f in own):
        return
    if local and name == "clipboard":
        add(component, read(TEXTS / "clipboard-origin-freerdp.txt"))
        add(component, read(TEXTS / "Apache-2.0.txt"))
    # Our own parts of the program are under the program's licence, LICENCE.
    if local and name in OURS:
        return
    supplied = TEXTS / f"{name}-{version}.txt"
    if supplied.is_file():
        add(component, read(supplied))
        return
    if not re.search(r" AND | WITH ", declared):
        for choice in ("Apache-2.0", "MPL-2.0", "BSL-1.0"):
            if choice in declared.split():
                authors = ", ".join(package.get("authors") or []) or "the authors of " + name
                where = package.get("repository") or (package["source"] or "").split("#")[0]
                add(component, f"Used under {choice}. Copyright {authors}. Source: {where}")
                add(component, read(TEXTS / f"{choice}.txt"))
                return
    for source in sorted(folder.glob("src/*.rs")):
        header = comment_header(source)
        if "copyright" in header.lower() and is_licence(header):
            add(component, header)
            return
    if "MIT" in declared.split() and not re.search(r" AND | WITH ", declared):
        authors = ", ".join(package.get("authors") or [])
        add(component, f"The published package of {name} ships no licence file. It declares the MIT licence"
                       + (f", authors: {authors}" if authors else " and names no authors") + ".")
        add(component, read(TEXTS / "MIT.txt"))
        return
    if not declared and exception(component, package, windows):
        return
    errors.append(f"Rust {name} {version}: no licence text (declared: {declared or 'nothing'})")


def cited_code(component, name, windows):
    """Notices for code taken from other projects, where this system compiles the file."""
    for c in json.loads(read(TEXTS / "CITED.json")):
        if c["crate"] != name or (c["windows_only"] and not windows):
            continue
        add(component, f"{c['file']} cites {c['project']} ({c['licence']}), by {c['authors']}:\n{c['address']}")
        add(component, read(TEXTS / c["notice"]))
        if c["gpl"]:
            add(component, read(TEXTS / "GPL-3.0.txt"))


def exception(component, package, windows):
    """A reviewed entry for a library without any licence statement, good for one commit only."""
    commit = (package["source"] or "").partition("#")[2]
    for entry in json.loads(read(TEXTS / "EXCEPTIONS.json")):
        if entry["name"] != package["name"] or entry["commit"] != commit:
            continue
        add(component, f"No licence statement was found for {entry['name']}. It is published by the RustDesk "
                       "project and used in its AGPL-3.0 app.\n"
                       f"Source: {entry['address']}, commit {commit}\n{entry['note']}")
        if entry["origin"]:
            add(component, read(TEXTS / entry["origin"]))
        # Code that its sources say they took from GPL projects, where this system compiles the file.
        cited = [c for c in entry.get("cited", []) if windows or not c["windows_only"]]
        for c in cited:
            add(component, f"{c['file']} cites {c['project']} ({c['licence']}), by {c['authors']}:\n{c['address']}")
        if cited:
            add(component, read(TEXTS / "GPL-3.0.txt"))
        return True
    return False


def hwcodec_externals(component, folder):
    """The graphics card SDK files that hwcodec compiles in on Windows carry their licence on top."""
    for external in ("AMF_", "nv-codec-headers", "Video_Codec_SDK", "MediaSDK", "nvEncDXGI"):
        found = False
        for base in sorted((folder / "externals").glob(external + "*")):
            for source in sorted(base.rglob("*")):
                if source.suffix.lower() in (".h", ".c", ".cpp"):
                    header = comment_header(source)
                    if "copyright" in header.lower() and is_licence(header):
                        add(f"{base.name} (in {component})", header)
                        found = True
        if not found and external != "nvEncDXGI":
            errors.append(f"hwcodec external {external}: no licence text")


# --- vcpkg ---

def vcpkg(triplet, windows):
    root = Path(os.environ["VCPKG_ROOT"]) / "installed" / triplet
    ports = {p.parent.name for p in root.glob("share/*/vcpkg_abi_info.txt")}
    wanted = {"aom", "ffmpeg", "libjpeg-turbo", "libvpx", "libyuv", "opus"} | ({"mfx-dispatch"} if windows else set())
    for port in sorted(wanted - ports):
        errors.append(f"vcpkg {port}: not installed for {triplet}")
    for port in sorted(ports):
        # Build tools, not part of the app.
        if port.startswith("vcpkg-") or port == "pkgconf":
            continue
        share = root / "share" / port
        if not (share / "copyright").is_file():
            errors.append(f"vcpkg {port} ({triplet}): no share/{port}/copyright")
            continue
        version = json.loads(read(share / "vcpkg.spdx.json"))["packages"][0]["versionInfo"]
        component = f"{port} {version} (vcpkg)"
        if port == "ffmpeg":
            component = ffmpeg(root, version, read(share / "copyright"))
        add(component, read(share / "copyright"))


def ffmpeg(root, version, copyright_text):
    """LGPL or GPL, and the options, as the built library itself says."""
    library = next((p for p in (root / "lib" / "libavutil.a", root / "lib" / "avutil.lib") if p.is_file()), None)
    data = library.read_bytes() if library else b""
    state = re.search(rb"libavutil license: ([A-Za-z0-9. ]+)", data)
    options = re.search(rb"--prefix=[\x20-\x7e]*", data)
    if not state or not options:
        errors.append(f"FFmpeg: the built library in {root.name} does not say its licence and options")
        return f"FFmpeg {version}"
    state = state.group(1).decode().strip()
    lesser = "LESSER GENERAL PUBLIC LICENSE" in copyright_text
    if lesser != state.startswith("LGPL"):
        errors.append(f"FFmpeg: built as {state}, but share/ffmpeg/copyright holds another text")
    # Options that name folders of the building computer are left out.
    kept = [o for o in options.group().decode().split() if "/" not in o and "\\" not in o]
    component = f"FFmpeg {version} ({root.name}), built as {state}"
    add(component, f"FFmpeg {version}, https://ffmpeg.org, built as {state} with these options:\n" + " ".join(kept))
    return component


# --- Dart and Flutter ---

def dependencies(pubspec):
    names, inside = [], False
    for line in read(pubspec).splitlines():
        if re.match(r"^\S", line):
            inside = line.startswith("dependencies:")
        elif inside and (found := re.match(r"^  ([A-Za-z0-9_]+):", line)):
            names.append(found.group(1))
    return names


def runtime_packages(flutter):
    """Name -> folder of every Dart package that the app depends on, not the tools used to build it."""
    config = json.loads(read(flutter / ".dart_tool" / "package_config.json"))
    folders = {}
    for p in config["packages"]:
        uri = p["rootUri"]
        if uri.startswith("file://"):
            from urllib.parse import urlsplit
            from urllib.request import url2pathname
            folders[p["name"]] = Path(url2pathname(urlsplit(uri).path))
        else:
            folders[p["name"]] = (flutter / ".dart_tool" / uri).resolve()
    found, waiting = {}, dependencies(flutter / "pubspec.yaml")
    while waiting:
        name = waiting.pop()
        if name in found:
            continue
        if name not in folders:
            errors.append(f"Dart {name}: not in package_config.json, run flutter pub get")
            continue
        found[name] = folders[name]
        waiting += dependencies(folders[name] / "pubspec.yaml")
    return found


def dart(assets, packages):
    notices = assets / "NOTICES.Z"
    if not notices.is_file():
        errors.append("Flutter: no NOTICES.Z in the app")
        return
    named = set()
    # Flutter's own collection: the engine with everything inside it, and each package that has a LICENSE file.
    for block in gzip.decompress(notices.read_bytes()).decode("utf-8").split("\n" + "-" * 80 + "\n"):
        head, _, text = block.strip("\n").partition("\n\n")
        names = head.split("\n")
        named.update(names)
        if text.strip():
            add(", ".join(names) + " (Flutter)", text)
    for needed in ("flutter", "skia"):
        if needed not in named:
            errors.append(f"Flutter: NOTICES.Z does not name {needed}")
    sdk = packages["flutter"].parents[1]
    for name, folder in sorted(packages.items()):
        # Flutter's own packages (sky_engine and others) repeat what NOTICES.Z already holds.
        if name in named or folder.is_relative_to(sdk):
            continue
        files = [f for f in top_files(folder) if is_licence(read(f))] or \
            [f for f in repository_files(folder) if is_licence(read(f))]
        version = re.search(r"(?m)^version:\s*(\S+)", read(folder / "pubspec.yaml"))
        component = f"{name} {version.group(1) if version else ''} (Dart)"
        supplied = TEXTS / f"dart-{name}-{version.group(1) if version else ''}.txt"
        if supplied.is_file():
            files = [supplied]
        if not files:
            errors.append(f"Dart {name}: no licence text in {folder.name}")
        for f in files:
            add(component, read(f))


def fonts(assets, flutter, packages):
    add("Icons (assets/*.svg)", "Part of the RustDesk source code, under the licence of the program (see LICENCE). "
        "Company logos among them are marks of their owners.")
    material = Path(packages["flutter"]).parents[1] / "bin/cache/artifacts/material_fonts/MaterialIcons_LICENSE.txt"
    for font in json.loads(read(assets / "FontManifest.json")):
        family = font["family"]
        if family == "MaterialIcons":
            source = material
        elif family == "PlusJakartaSans":
            source = flutter / "assets" / "fonts" / "PlusJakartaSans-OFL.txt"
        elif family in OWN_FONTS:
            add(f"Font {family}", "Part of the RustDesk source code, under the licence of the program (see LICENCE).")
            continue
        elif family.startswith("packages/") and family.split("/")[1] in packages:
            continue  # the package's licence covers it
        else:
            errors.append(f"Font {family}: unknown, add its licence to licences.py")
            continue
        if source.is_file():
            add(f"Font {family}", read(source))
        else:
            errors.append(f"Font {family}: {source.name} is missing")


# --- native parts of the app ---

def pods(app, flutter, packages):
    """CocoaPods: every framework in the app is Flutter, a Dart plugin or a pod with its own licence."""
    plugins = {spec.stem for folder in packages.values() for spec in folder.glob("*/*.podspec")}
    folder = flutter / "macos" / "Pods"
    others = {p.name for p in folder.iterdir() if p.is_dir()} - \
        {"Headers", "Local Podspecs", "Pods.xcodeproj", "Target Support Files"}
    for code in sorted((app / "Contents" / "Frameworks").iterdir()):
        name = code.name.removesuffix(".framework")
        if name not in plugins | others | {"App", "FlutterMacOS", "liblibrustdesk.dylib"}:
            errors.append(f"{code.name} is in the app, but its licence is unknown")
    for name in sorted(others):
        files = [f for f in licence_files(folder / name) if is_licence(read(f))]
        if not files:
            errors.append(f"CocoaPods {name}: no licence text")
        for f in files:
            add(f"{name} (CocoaPods)", read(f))


def dlls(release, packages):
    known = {"flutter_windows.dll", "librustdesk.dll", "dylib_virtual_display.dll"}
    known |= {f"{name}_plugin.dll" for name in packages}
    for dll in sorted(release.rglob("*.dll")):
        if dll.name not in known:
            errors.append(f"{dll.name} is in the app, but its licence is unknown")


def main():
    args = argparse.ArgumentParser()
    args.add_argument("app", type=Path)
    args.add_argument("--flutter-dir", type=Path, required=True)
    args.add_argument("--out", type=Path, required=True)
    given = args.parse_args()
    app, flutter = given.app.resolve(), given.flutter_dir.resolve()
    windows = app.suffix != ".app"
    if windows:
        assets = app / "data" / "flutter_assets"
        targets, triplets = ["x86_64-pc-windows-msvc"], ["x64-windows-static"]
    else:
        assets = app / "Contents/Frameworks/App.framework/Resources/flutter_assets"
        name = app.name.removesuffix(".app")
        archs = run("lipo", "-archs", str(app / "Contents" / "MacOS" / name)).split()
        targets = [{"arm64": "aarch64-apple-darwin", "x86_64": "x86_64-apple-darwin"}[a] for a in archs]
        triplets = [{"arm64": "arm64-osx", "x86_64": "x64-osx"}[a] for a in archs]
    rust(targets, WINDOWS_FEATURES if windows else MAC_FEATURES, windows)
    for triplet in triplets:
        vcpkg(triplet, windows)
    packages = runtime_packages(flutter)
    if "flutter" not in packages:
        sys.exit("flutter is not among the app's packages: run flutter pub get")
    dart(assets, packages)
    fonts(assets, flutter, packages)
    if windows:
        dlls(app, packages)
    else:
        pods(app, flutter, packages)

    if errors:
        print("\n".join(f"LICENCE ERROR {e}" for e in errors), file=sys.stderr)
        sys.exit(f"{len(errors)} libraries without a usable licence text: nothing written")

    texts = {}
    for component, text in entries:
        texts.setdefault(text, []).append(component)
    names = sorted({component for component, _ in entries}, key=str.lower)
    line = "\n" + "=" * 80 + "\n"
    body = [
        "Third-party software in DeskInvolve\n\n"
        "DeskInvolve itself is a modified version of RustDesk, under the GNU Affero General Public\n"
        "License version 3 (file LICENCE, see also NOTICE.txt). It contains the software below.\n"
        "Source code of DeskInvolve: https://github.com/softwareswebinvolve/deskinvolve-app\n",
        "\n".join(names),
    ]
    body += ["\n".join(used) + "\n\n" + text for text, used in texts.items()]
    given.out.write_text(line.join(body) + "\n", encoding="utf-8")
    print(f"licences: {len(names)} components, {len(texts)} texts, {given.out.stat().st_size} bytes")


if __name__ == "__main__":
    main()
