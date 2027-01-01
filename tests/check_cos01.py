#!/usr/bin/env python3
"""Repo entry point for the COS-01 offline cosmetic validator."""

from __future__ import annotations

import runpy
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
runpy.run_path(str(ROOT / "assets/blender/gemini/validate_cos01_30_cosmetics.py"), run_name="__main__")
