"""Offline static & contract validator for Floor2To5Specs.luau (no Luau/Studio needed)."""

from __future__ import annotations

import math
from pathlib import Path
import re
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _check_balanced_luau(path: Path, src: str) -> None:
    cleaned_lines: list[str] = []
    for line in src.splitlines():
        line = re.sub(r"--.*$", "", line)
        line = re.sub(r'"[^"]*"', '""', line)
        line = re.sub(r"`[^`]*`", '""', line)
        cleaned_lines.append(line)
    text = "\n".join(cleaned_lines)
    opens = 0
    for line in cleaned_lines:
        if re.search(r"\bif\b.+\bthen\b.+\belse\b", line):
            rest = re.sub(r"\b(?:else)?if\b.+\bthen\b.+\belse\b", "", line)
            opens += len(re.findall(r"\b(?:function|do|repeat)\b", rest))
        else:
            opens += len(re.findall(r"\b(?:function|do|then|repeat)\b", line))
            opens -= len(re.findall(r"\belseif\b", line))
    closes = len(re.findall(r"\b(?:end|until)\b", text))
    if opens != closes:
        fail(f"{path.name}: unbalanced Luau blocks (opens={opens}, closes={closes})")


def main() -> None:
    spec_path = ROOT / "src/client/VFX/Combat/Floor2To5Specs.luau"
    test_path = ROOT / "tests/vfx_floor2_5_enemies.luau"
    doc_path = ROOT / "docs/vfx/FLOOR_2_5_ENEMY_VFX.md"
    for p in (spec_path, test_path, doc_path):
        if not p.exists() or p.stat().st_size < 100:
            fail(f"missing or empty: {p}")

    spec = spec_path.read_text(encoding="utf-8")
    test_src = test_path.read_text(encoding="utf-8")
    for p, txt in ((spec_path, spec), (test_path, test_src)):
        if not txt.startswith("--!strict"):
            fail(f"{p.name}: must start with --!strict")
        _check_balanced_luau(p, txt)

    code_only = "\n".join(re.sub(r"--.*$", "", ln) for ln in spec.splitlines())
    for tok in ("RemoteEvent", "RemoteFunction", "Bootstrap", "DataStore", "LightingPresets", "Humanoid", "TELL_GOLD", "SolidGold", "DoubleDashedGold"):
        if tok in code_only:
            fail(f"forbidden ref in Floor2To5Specs.luau: {tok}")

    expected_ids = [
        "CantorBolt",
        "CantorHymn",
        "CantorRetreat",
        "WardenSlam",
        "WardenSweep",
        "WardenGuard",
        "SentinelCleave",
        "SentinelPulse",
        "SentinelGlyph",
        "SentinelRush",
        "SentinelRecover",
        "SentinelKneel",
    ]
    for tid in expected_ids:
        m = re.search(rf"{tid}\s*=\s*\{{(.*?)\n\t\}},", spec, re.DOTALL)
        if not m:
            fail(f"missing tell spec block: {tid}")
        blk = m.group(1)
        if "requiresActorCleanup = true" not in blk:
            fail(f"{tid}: must set requiresActorCleanup = true")
        if "usesTemporaryLight = false" not in blk:
            fail(f"{tid}: must keep usesTemporaryLight = false")
        if tid in ("CantorHymn", "SentinelGlyph") and "usesCenter = true" not in blk:
            fail(f"{tid}: must set usesCenter = true")
        if tid == "SentinelKneel":
            if 'signalKind = "PoseOnly"' not in blk:
                fail("SentinelKneel must be marked signalKind = \"PoseOnly\"")
        else:
            if 'signalKind = "Tell"' not in blk:
                fail(f"{tid} must be marked signalKind = \"Tell\"")
        if tid == "SentinelRecover" and "baseParticles = 0" not in blk:
            fail("SentinelRecover must stay passive (baseParticles = 0)")

    # Verify all resting emissive & per-enemy tell colors stay >= 120 RGB dist from deprecated yellow/gold #F5C542
    tell = (245, 197, 66)
    for var in ("CANTOR_REST", "WARDEN_REST", "SENTINEL_REST", "CANTOR_TELL", "WARDEN_TELL", "SENTINEL_TELL"):
        vm = re.search(rf"{var}\s*=\s*rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", spec)
        if not vm:
            fail(f"missing {var}")
        c = (int(vm.group(1)), int(vm.group(2)), int(vm.group(3)))
        d = math.sqrt(sum((a - b) ** 2 for a, b in zip(c, tell)))
        if d < 120.0:
            fail(f"{var} too close to deprecated yellow/gold #F5C542 (dist={d:.1f})")

    print(
        f"PASS: check_vfx_floor2_5.py (12 #100 specs [11 Tell + 1 PoseOnly], --!strict, balanced Luau, "
        f"no gold/yellow enemy tells, usesCenter verified, 0 extra lights, 6 colors >=120 from #F5C542)"
    )


if __name__ == "__main__":
    main()
