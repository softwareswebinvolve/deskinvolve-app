"""Checks a built Windows app folder, or one finished file: check_app.py <folder or file>
Fails if the licence is missing, if a library that must not be shipped is inside, if our real server key or update key is not inside, or if a file holds something
that must not reach other people: the builder's home folder, test keys or foreign servers. Windows
programs hold text in two encodings, so both are searched. A packed file (exe, msi) is searched as
it is: check its unpacked content too, and set CHECK_PACKED=1, because the keys are not visible in it."""
import ctypes
import os
import sys
from pathlib import Path

target = Path(sys.argv[1])
if not target.exists():
    sys.exit(f"{target} does not exist")
files = [target] if target.is_file() else [f for f in target.rglob("*") if f.is_file()]
bad = []
if target.is_dir():
    bad = [f"MISSING {n}" for n in ("LICENCE", "NOTICE.txt", "THIRD-PARTY-LICENCES.txt") if not any(target.rglob(n))]

home = os.environ["USERPROFILE"]
short = ctypes.create_unicode_buffer(1024)
ctypes.windll.kernel32.GetShortPathNameW(home, short, 1024)
homes = {h for h in (home, short.value) if h}
# D:\... , D:/... , D:\\... and /d/...
homes |= {form for h in homes for form in (h.replace("\\", "/"), h.replace("\\", "\\\\"),
                                           "/" + h[0] + h[2:].replace("\\", "/"))}
texts = {h: "the builder's home folder" for h in homes}
texts |= {t: t for t in (
    "/c/Users/", "DESKINVOLVE_LOCAL_WEBSITE_PORT", "DESKINVOLVE-DUMMY",
    # DUMMY_SERVER_KEY, DUMMY_UPDATE_KEY and RustDesk's own key, see build_brand.rs
    "REVTS0lOVk9MVkUtRFVNTVktS0VZLVRFU1RTLU9OTFk=", "rI4+0sdhmCLfxdy5JLLNw/CXH1mwB69YZkoFPLdMh1w=",
    "OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw=",
    "stun.antisip.com", "stun.cloudflare.com", "stun.l.google.com", "stun.nextcloud.com", "nip.io",
    "api.rustdesk.com", "admin.rustdesk.com", "rs-ny.rustdesk.com")}
# The public update key of the released apps: a build with any other key, such as
# a throwaway key for tests, must never be released.
wanted = {"server": os.environ.get("DESKINVOLVE_SERVER_KEY", ""),
          "update": "PqxzIbLDB9h8E4JFXeYakwhI5bdjSrRWoaWzQM1WdJY="}
# Written into the library by res/vcpkg/ffmpeg/portfile.cmake: version and port-version of vcpkg.json there.
ffmpeg = "(DeskInvolve FFmpeg 7.1.6-1)"
found = set()
# Microsoft sample code under MS-PL; our apps never load it. A packed file holds the names of what it
# packs as plain text, so there the name is searched for.
unwanted = "dylib_virtual_display.dll"
for file in files:
    data = file.read_bytes()
    lower = data.lower()
    packed = file == target and os.environ.get("CHECK_PACKED") == "1"
    if file.name.lower() == unwanted or (packed and any(unwanted.encode(e) in lower for e in ("utf-8", "utf-16-le"))):
        bad.append(f"MUST NOT BE SHIPPED: {unwanted} (in {file.name if file == target else file.relative_to(target)})")
    found |= {name for name, key in wanted.items() if key and key.encode() in data}
    if ffmpeg.encode() in data:
        found.add("ffmpeg")
    for text, name in texts.items():
        if any(text.lower().encode(e) in lower for e in ("utf-8", "utf-16-le")):
            bad.append(f"FOUND {name} in {file.name if file == target else file.relative_to(target)}")
if os.environ.get("CHECK_PACKED") != "1":
    if not wanted["server"]:
        bad.append("Set DESKINVOLVE_SERVER_KEY first")
    if "ffmpeg" not in found:
        bad.append(f"OLD FFmpeg, not {ffmpeg}: run cargo clean --release -p hwcodec and build again")
    bad += [f"MISSING the real {name} key" for name, key in wanted.items() if key and name not in found]
print("\n".join(dict.fromkeys(bad)) or f"{len(files)} file(s) clean")
sys.exit(bool(bad))
