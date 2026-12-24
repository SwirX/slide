#!/usr/bin/env python3
"""Render the branding icon to every platform's expected file.

Written instead of using flutter_launcher_icons because that package needs a
raster source and re-derives every size from it, which softens the 16px favicon.
Rendering each size straight from the SVG with rsvg-convert keeps the glyph
crisp at every scale, and the ICO is assembled here so Windows gets real
multi-resolution frames rather than one upscaled bitmap.

Usage:
    python3 tool/make_icons.py [--check] [--only android ios macos windows web]
"""

from __future__ import annotations

import argparse
import shutil
import struct
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DESIGN_DIR = REPO_ROOT / "design"
MASTER_SVG = DESIGN_DIR / "icon_master.svg"
FOREGROUND_SVG = DESIGN_DIR / "icon_foreground.svg"

PLATE_COLOR = "#111318"
ACCENT_COLOR = "#5B8DEF"

ANDROID_DENSITIES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}

# Android adaptive layers are 108dp with the glyph inside the inner 72dp.
ANDROID_ADAPTIVE_DENSITIES = {
    "mdpi": 108,
    "hdpi": 162,
    "xhdpi": 216,
    "xxhdpi": 324,
    "xxxhdpi": 432,
}

IOS_SIZES = [
    ("Icon-App-20x20@1x.png", 20),
    ("Icon-App-20x20@2x.png", 40),
    ("Icon-App-20x20@3x.png", 60),
    ("Icon-App-29x29@1x.png", 29),
    ("Icon-App-29x29@2x.png", 58),
    ("Icon-App-29x29@3x.png", 87),
    ("Icon-App-40x40@1x.png", 40),
    ("Icon-App-40x40@2x.png", 80),
    ("Icon-App-40x40@3x.png", 120),
    ("Icon-App-60x60@2x.png", 120),
    ("Icon-App-60x60@3x.png", 180),
    ("Icon-App-76x76@1x.png", 76),
    ("Icon-App-76x76@2x.png", 152),
    ("Icon-App-83.5x83.5@2x.png", 167),
    ("Icon-App-1024x1024@1x.png", 1024),
]

MACOS_SIZES = [16, 32, 64, 128, 256, 512, 1024]

WINDOWS_ICO_SIZES = [16, 24, 32, 48, 64, 128, 256]

WEB_SIZES = [("Icon-192.png", 192), ("Icon-512.png", 512)]
WEB_MASKABLE_SIZES = [("Icon-maskable-192.png", 192), ("Icon-maskable-512.png", 512)]

# Sizes the app itself loads at runtime, for the window icon and the About panel.
APP_ASSET_SIZES = [32, 64, 128, 256, 512, 1024]


class IconError(RuntimeError):
    pass


def require_renderer() -> str:
    renderer = shutil.which("rsvg-convert")
    if renderer is None:
        raise IconError(
            "rsvg-convert not found; install librsvg2-bin to generate icons"
        )
    return renderer


def render_png(source: Path, destination: Path, size: int) -> Path:
    destination.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            require_renderer(),
            "--width",
            str(size),
            "--height",
            str(size),
            "--output",
            str(destination),
            str(source),
        ],
        check=True,
        capture_output=True,
    )
    return destination


def build_android(staging: Path) -> list[Path]:
    written = []
    res_dir = REPO_ROOT / "android" / "app" / "src" / "main" / "res"

    for density, size in ANDROID_DENSITIES.items():
        target = res_dir / f"mipmap-{density}" / "ic_launcher.png"
        written.append(render_png(MASTER_SVG, target, size))

    for density, size in ANDROID_ADAPTIVE_DENSITIES.items():
        written.append(
            render_png(
                FOREGROUND_SVG,
                res_dir / f"mipmap-{density}" / "ic_launcher_foreground.png",
                size,
            )
        )

    values_dir = res_dir / "values"
    values_dir.mkdir(parents=True, exist_ok=True)
    colors = values_dir / "ic_launcher_background.xml"
    colors.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<resources>\n"
        f'    <color name="ic_launcher_background">{PLATE_COLOR}</color>\n'
        "</resources>\n"
    )
    written.append(colors)

    anydpi = res_dir / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    adaptive = anydpi / "ic_launcher.xml"
    adaptive.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        "</adaptive-icon>\n"
    )
    written.append(adaptive)

    del staging
    return written


def build_ios(staging: Path) -> list[Path]:
    icon_set = (
        REPO_ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    )
    written = []
    for filename, size in IOS_SIZES:
        written.append(render_png(MASTER_SVG, icon_set / filename, size))
    del staging
    return written


def build_macos(staging: Path) -> list[Path]:
    icon_set = (
        REPO_ROOT / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    )
    written = []
    for size in MACOS_SIZES:
        written.append(
            render_png(MASTER_SVG, icon_set / f"app_icon_{size}.png", size)
        )
    del staging
    return written


def build_windows(staging: Path) -> list[Path]:
    frames = []
    for size in WINDOWS_ICO_SIZES:
        frame = staging / f"win-{size}.png"
        render_png(MASTER_SVG, frame, size)
        frames.append((size, frame.read_bytes()))

    destination = REPO_ROOT / "windows" / "runner" / "resources" / "app_icon.ico"
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_bytes(_assemble_ico(frames))
    return [destination]


def build_web(staging: Path) -> list[Path]:
    written = []
    written.append(render_png(MASTER_SVG, REPO_ROOT / "web" / "favicon.png", 32))
    icons_dir = REPO_ROOT / "web" / "icons"
    for filename, size in WEB_SIZES:
        written.append(render_png(MASTER_SVG, icons_dir / filename, size))
    for filename, size in WEB_MASKABLE_SIZES:
        written.append(render_png(FOREGROUND_SVG, icons_dir / filename, size))
    del staging
    return written


def build_app_assets(staging: Path) -> list[Path]:
    """Runtime assets: the window icon and the About panel mark."""
    assets = REPO_ROOT / "assets" / "branding"
    written = []
    for size in APP_ASSET_SIZES:
        written.append(render_png(MASTER_SVG, assets / f"icon-{size}.png", size))
    written.append(
        render_png(MASTER_SVG, assets / "icon.png", 512)
    )
    del staging
    return written


def _assemble_ico(frames: list[tuple[int, bytes]]) -> bytes:
    """Pack PNG frames into an ICO container.

    Written by hand because ImageMagick is not installed and Pillow's ICO
    writer re-encodes from a single source bitmap, which would discard the
    per-size renders this script just produced.
    """
    count = len(frames)
    header = struct.pack("<HHH", 0, 1, count)
    directory = b""
    payload = b""
    offset = 6 + count * 16

    for size, data in frames:
        # 256 is stored as 0 in the directory, per the ICO spec.
        stored = 0 if size >= 256 else size
        directory += struct.pack(
            "<BBBBHHII",
            stored,
            stored,
            0,
            0,
            1,
            32,
            len(data),
            offset,
        )
        payload += data
        offset += len(data)

    return header + directory + payload


BUILDERS = {
    "android": build_android,
    "ios": build_ios,
    "macos": build_macos,
    "windows": build_windows,
    "web": build_web,
    "app": build_app_assets,
}


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate platform app icons.")
    parser.add_argument(
        "--only",
        nargs="+",
        choices=sorted(BUILDERS),
        help="generate a subset of platforms",
    )
    arguments = parser.parse_args()

    targets = arguments.only or sorted(BUILDERS)
    staging = REPO_ROOT / "build" / "icon-staging"
    staging.mkdir(parents=True, exist_ok=True)

    try:
        written = []
        for target in targets:
            produced = BUILDERS[target](staging)
            written.extend(produced)
            print(f"{target}: {len(produced)} files")
    except IconError as error:
        print(str(error), file=sys.stderr)
        return 2
    except subprocess.CalledProcessError as error:
        stderr = error.stderr.decode() if error.stderr else ""
        print(f"renderer failed: {stderr.strip()}", file=sys.stderr)
        return 2
    finally:
        shutil.rmtree(staging, ignore_errors=True)

    print(f"{len(written)} files written")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
