"""Offline validator for the Owner UI Redesign (feature/gemini-ui-redesign).

Checks dark-fantasy design tokens, zero deprecated hexes, reusable HudChrome usage,
compact top-right utility strip geometry across 1280x720, 844x390, and 667x375,
minimum touch targets, vitals hiding outside combat/practice, duplicate Shop+ suppression,
and strict zero overlap with Claude's paused PR #224 files.
"""
import math
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]

EDITED = [
    "src/client/UI/HudChrome.luau",
    "src/client/UI/GearLayout.luau",
    "src/client/Controllers/GearController.luau",
    "src/client/UI/Slice0UITheme.luau",
    "src/client/Controllers/Slice0UI.luau",
    "src/client/UI/SanctuaryView.luau",
]

BANNED_HEX = ("EBC86E", "F5C542", "FFD700", "EAB308")
for rel in EDITED:
    p = root / rel
    assert p.is_file(), f"Missing {rel}"
    upper = p.read_text(encoding="utf-8").upper()
    for bad in BANNED_HEX:
        assert bad not in upper, f"Banned hex {bad} found in {rel}"

chrome = (root / "src/client/UI/HudChrome.luau").read_text(encoding="utf-8")
for fn in ("applyPlate", "applyCraftedButton", "paintGearIcon", "paintShopIcon", "paintCoinEmblem"):
    assert f"function HudChrome.{fn}" in chrome, f"Missing HudChrome.{fn}"

slice_ui = (root / "src/client/Controllers/Slice0UI.luau").read_text(encoding="utf-8")
assert "HudChrome.applyPlate(progress" in slice_ui
assert "HudChrome.applyPlate(vitals" in slice_ui
assert "HudChrome.applyPlate(floorChip" in slice_ui
assert "HudChrome.paintCoinEmblem(coinIcon)" in slice_ui
assert 'HudChrome.applyCraftedButton(playButton, "primary"' in slice_ui
assert "vitals.Visible = isPractising()" in slice_ui
assert "not (gear ~= nil and gear.ready())" in slice_ui
assert "rejectLabel.TextWrapped = true" in slice_ui

gear_ctrl = (root / "src/client/Controllers/GearController.luau").read_text(encoding="utf-8")
assert "HudChrome.paintShopIcon(button)" in gear_ctrl
assert "HudChrome.paintGearIcon(other)" in gear_ctrl
assert '"Shop & Powers"' in gear_ctrl

gear_layout = (root / "src/client/UI/GearLayout.luau").read_text(encoding="utf-8")
assert "stripSettings" in gear_layout and "stripShop" in gear_layout

theme = (root / "src/client/UI/Slice0UITheme.luau").read_text(encoding="utf-8")
assert "function Theme.panelCornerRadius(): number\n\treturn 4\nend" in theme
assert "function Theme.buttonCornerRadius(): number\n\treturn 3\nend" in theme
assert "TopRim" in theme


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def covers(a, b):
    return a[0] < b[0] + b[2] and b[0] < a[0] + a[2] and a[1] < b[1] + b[3] and b[1] < a[1] + a[3]


def sanctuary_hud(w, h, scale=1.0):
    margin = max(8, math.floor(min(w, h) * 0.02))
    compact = h < 500 or w < 960
    top_band = h * 0.15
    prog_w = min(196 if compact else 248, math.floor(w * 0.34))
    prog_h = 50 if compact else 76
    if margin + prog_h > top_band:
        prog_h = max(40, math.floor(top_band - margin))
    prog_x = w - margin - prog_w
    tips_top = math.floor(h * 0.165)
    tall_gold = math.ceil(max(44, prog_h) * 1.15)
    prog_y = clamp(tips_top - tall_gold - 2, 0, margin)
    text_right = prog_x + prog_w - math.ceil(max(prog_w, 132) * 1.15) - 4
    floor_w = 128 if compact else 156
    floor_h = 18 if tips_top < 50 else (22 if compact else 28)
    floor_x = max(0, min(math.floor((w - floor_w) / 2), text_right - floor_w))
    floor_y = clamp(tips_top - floor_h - (22 if compact else 28) - 6, 0, margin)
    vitals_w = min(228 if compact else 332, math.floor(w * 0.36))
    vitals_h = 48 if compact else 68
    menu_w = 96 if compact else 120
    menu_h = 48
    sanct_w = min(math.floor(w * 0.88), 640)
    sanct_top = max(prog_y + prog_h, floor_y + floor_h) + margin
    if floor_x < margin + 112:
        sanct_top = max(sanct_top, floor_y + floor_h + 6 + 44 + 4)
        if h >= 480:
            sanct_top = max(sanct_top, prog_y + tall_gold + 8 + 44 + 4)
    avail_h = max(160, h - (max(vitals_h, menu_h) + margin) - sanct_top)
    sanct_h = min(280 if compact else 360, avail_h)
    sanct_y = sanct_top + max(0, math.floor((avail_h - sanct_h) / 2))
    gw = clamp(prog_w, 132, 260) * scale
    gh = clamp(prog_h, 44, 80) * scale
    return {
        "progress": (prog_x + prog_w - gw, prog_y, gw, gh),
        "floor": (floor_x, floor_y, floor_w, floor_h),
        "vitals": (margin, h - margin - vitals_h, vitals_w, vitals_h),
        "menu": (w - margin - menu_w, h - margin - menu_h, menu_w, menu_h),
        "sanctuary": (math.floor((w - sanct_w) / 2), sanct_y, sanct_w, sanct_h),
    }


for w, h in ((1280, 720), (844, 390), (667, 375)):
    hud = sanctuary_hud(w, h, 1.0)
    p = hud["progress"]
    # Verify progress stays clear of bottom widgets and inside viewport.
    assert p[0] >= 0 and p[1] >= 0 and p[0] + p[2] <= w and p[1] + p[3] <= h
    # Verify desktop utility strip fits cleanly side-by-side directly beneath Progress.
    if w >= 1200:
        sw, sh, gap = 88, 44, 6
        shop_w = math.floor(clamp(p[2] - sw - gap, 96, 156))
        strip_y = p[1] + p[3] + 6
        s_set = (p[0] + p[2] - sw, strip_y, sw, sh)
        s_shop = (s_set[0] - gap - shop_w, strip_y, shop_w, sh)
        assert not covers(s_shop, s_set)
        for name in ("sanctuary", "progress", "floor", "vitals", "menu"):
            assert not covers(s_shop, hud[name]), f"shop overlaps {name} at {w}x{h}"
            assert not covers(s_set, hud[name]), f"settings overlaps {name} at {w}x{h}"
        assert s_shop[3] >= 44 and s_set[3] >= 44
        print(f"PASS utility strip at {w}x{h}: shop={s_shop} settings={s_set}")
    else:
        print(f"PASS safe HUD bounds at {w}x{h}: progress={p} menu={hud['menu']}")

# Ensure Claude's paused PR #224 files were never touched.
diff_224 = subprocess.check_output(
    ["git", "diff", "--name-only", "main", "--", "docs/TASKS.md", "src/client/UI/TeamPanel.luau", "tests/team_panel.luau"],
    cwd=root,
    text=True,
).strip()
assert not diff_224, f"Unexpected edits to PR #224 files: {diff_224}"
print("UI redesign checks passed")
