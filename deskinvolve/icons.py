#!/usr/bin/env python3
"""Makes every icon file from flutter/assets/deskinvolve_mark.svg (needs Pillow).

    cd flutter && DESKINVOLVE_ICONS=/tmp/icons flutter test test/deskinvolve/icons_test.dart
    python3 deskinvolve/icons.py /tmp/icons

The results are committed, so a normal build needs neither step.
"""

import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SIZES = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]


def main(drawn):
    def load(name):
        return Image.open(drawn / f"{name}.png").convert("RGBA")

    def small(image, size):
        return image.resize((size, size), Image.LANCZOS)

    for app in ("support", "team"):
        out = ROOT / "deskinvolve" / "icons" / app
        out.mkdir(parents=True, exist_ok=True)
        image = load(app)
        image.save(out / "icon.png", optimize=True)
        image.save(out / "AppIcon.icns")
        # Windows icons fill their square.
        image.crop((100, 100, 924, 924)).save(out / "icon.ico", sizes=[(s, s) for s in SIZES])
    # The same small signs for both apps.
    mark = load("mark")
    small(mark, 256).save(ROOT / "res" / "tray-icon.ico", sizes=[(32, 32)])
    mono = load("mono")
    small(mono, 60).save(ROOT / "res" / "mac-tray-dark-x2.png")
    white = Image.new("RGBA", mono.size, (255, 255, 255, 0))
    white.putalpha(mono.getchannel("A"))
    small(white, 48).save(ROOT / "res" / "mac-tray-light-x2.png")


main(Path(sys.argv[1]))
