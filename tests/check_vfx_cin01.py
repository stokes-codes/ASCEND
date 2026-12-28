"""Offline static & contract validator for CIN-01 ascent VFX prototype (no Luau/Studio needed)."""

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
    # Strip single-line comments and string literals before counting block keywords.
    # Ignore Luau ternary `if <cond> then <expr> else <expr>` expressions (which do not take `end`).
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
            # Subtract any `elseif ... then ... else` single-line expression tokens; keep other opens
            rest = re.sub(r"\b(?:else)?if\b.+\bthen\b.+\belse\b", "", line)
            opens += len(re.findall(r"\b(?:function|do|repeat)\b", rest))
        else:
            opens += len(re.findall(r"\b(?:function|do|then|repeat)\b", line))
            opens -= len(re.findall(r"\belseif\b", line))
    closes = len(re.findall(r"\b(?:end|until)\b", text))
    if opens != closes:
        fail(f"{path.name}: unbalanced Luau blocks (opens={opens}, closes={closes})")


def main() -> None:
    required = [
        ROOT / "docs/vfx/CIN01_ASCENSION_AND_STORY_VFX.md",
        ROOT / "src/client/VFX/Cinematics/AscentSpecs.luau",
        ROOT / "src/client/VFX/Cinematics/AscentPrototype.luau",
        ROOT / "tests/vfx_cin01_ascent.luau",
        ROOT / "tests/check_vfx_cin01.py",
    ]
    for p in required:
        if not p.exists() or p.stat().st_size < 100:
            fail(f"missing or empty file: {p}")

    specs_path = ROOT / "src/client/VFX/Cinematics/AscentSpecs.luau"
    proto_path = ROOT / "src/client/VFX/Cinematics/AscentPrototype.luau"
    test_path = ROOT / "tests/vfx_cin01_ascent.luau"
    doc_path = ROOT / "docs/vfx/CIN01_ASCENSION_AND_STORY_VFX.md"

    specs = specs_path.read_text(encoding="utf-8")
    proto = proto_path.read_text(encoding="utf-8")
    test_src = test_path.read_text(encoding="utf-8")
    doc = doc_path.read_text(encoding="utf-8")

    for p, txt in ((specs_path, specs), (proto_path, proto), (test_path, test_src)):
        if not txt.startswith("--!strict"):
            fail(f"{p.name}: must start with --!strict")
        _check_balanced_luau(p, txt)

    forbidden = [
        "RemoteEvent",
        "RemoteFunction",
        "Bootstrap",
        "LightingPresets",
        "DataStore",
        "AwardReward",
        "UnlockCheckpoint",
    ]
    for p, txt in ((specs_path, specs), (proto_path, proto)):
        code_only = "\n".join(re.sub(r"--.*$", "", ln) for ln in txt.splitlines())
        for tok in forbidden:
            if tok in code_only:
                fail(f"{p.name}: forbidden reference '{tok}'")

    variants = [
        "F5_Prototype",
        "F25_CinderlockToAbyss",
        "F50_GlasscrownToRift",
        "F75_RiftmasonToKingdom",
        "F100_UncrownedBeyond",
    ]
    for vid in variants:
        m = re.search(rf"{vid}\s*=\s*\{{(.*?)\n\t\}},", specs, re.DOTALL)
        if not m:
            fail(f"missing variant block: {vid}")
        blk = m.group(1)

        dm = re.search(r"duration\s*=\s*([0-9.]+)", blk)
        if not dm or not (3.0 <= float(dm.group(1)) <= 5.0):
            fail(f"{vid}: duration out of [3.0, 5.0]")

        if "requiresDurableCommit = true" not in blk:
            fail(f"{vid}: missing requiresDurableCommit = true")

        if vid == "F5_Prototype":
            if "isPermanentCheckpoint = false" not in blk:
                fail("F5_Prototype must set isPermanentCheckpoint = false")
        else:
            if "isPermanentCheckpoint = true" not in blk:
                fail(f"{vid}: expected isPermanentCheckpoint = true")

        if vid == "F100_UncrownedBeyond":
            if "containsFalseSummitReveal = true" not in blk:
                fail("F100_UncrownedBeyond must set containsFalseSummitReveal = true")
        else:
            if "containsFalseSummitReveal = false" not in blk:
                fail(f"{vid}: must set containsFalseSummitReveal = false")
            low = blk.lower()
            if "false summit" in low or "+50" in low:
                fail(f"{vid}: spoiler text detected in pre-F100 variant block")

    # Budget caps
    for pat, label, limit in (
        (r"maxTransientParts\s*=\s*(\d+)", "maxTransientParts", 14),
        (r"maxEmitters\s*=\s*(\d+)", "maxEmitters", 3),
        (r"maxShadowedLights\s*=\s*(\d+)", "maxShadowedLights", 0),
        (r"maxUnshadowedLights\s*=\s*(\d+)", "maxUnshadowedLights", 1),
    ):
        bm = re.search(pat, specs)
        if not bm or int(bm.group(1)) > limit:
            fail(f"budget {label} missing or exceeds {limit}")

    # tellGold #F5C542 RGB distance >= 120 check for every rgb(r, g, b) call
    tell = (245, 197, 66)
    rgb_matches = re.findall(r"rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)", specs)
    if len(rgb_matches) < 10:
        fail(f"expected >= 10 rgb() specs, got {len(rgb_matches)}")
    for rs, gs, bs in rgb_matches:
        c = (int(rs), int(gs), int(bs))
        d = math.sqrt(sum((a - b) ** 2 for a, b in zip(c, tell)))
        if d < 120.0:
            fail(f"color {c} too close to tellGold #F5C542 (dist={d:.1f} < 120)")

    # Doc sanity check
    if "NOT a permanent checkpoint" not in doc or "F100_UncrownedBeyond" not in doc:
        fail("CIN01 doc missing key F5 non-checkpoint or F100 reveal notes")

    print(
        f"PASS: check_vfx_cin01.py (5 files, 5 variants, --!strict, balanced Luau, "
        f"0 forbidden refs, F5 non-checkpoint, F100-only reveal, {len(rgb_matches)} colors >=120 from tellGold)"
    )


if __name__ == "__main__":
    main()
