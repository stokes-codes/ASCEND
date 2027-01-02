"""Build labeled 2x2 Blender EEVEE contact sheet + Roblox-native Reference & Circulation Board.

Uses macOS native AppKit/CoreGraphics via make_sheets.swift (zero pip dependencies)
when Pillow is not installed.
"""
from __future__ import annotations

from pathlib import Path
import shutil
import subprocess
import sys

DIR = Path(__file__).resolve().parent


def main() -> None:
    try:
        import PIL  # noqa: F401
        print("[ART-17] Pillow detected; delegating to Swift sheet renderer for consistent typography.")
    except ImportError:
        pass
    swift = shutil.which("swift")
    if not swift:
        sys.exit("Neither Pillow nor macOS swift is available to composite contact sheets.")
    subprocess.run([swift, str(DIR / "make_sheets.swift"), str(DIR)], check=True)


if __name__ == "__main__":
    main()
