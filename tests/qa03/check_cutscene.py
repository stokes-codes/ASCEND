"""QA03-003 and QA03-004 static and layout-math checks. No Roblox Studio."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
CUTSCENE = (ROOT / "src/client/UI/CutsceneOverlay.luau").read_text()
THEME = (ROOT / "src/client/UI/Slice0UITheme.luau").read_text()


def fail(message: str) -> None:
    raise AssertionError(message)


def line_of(text: str, needle: str) -> int:
    index = text.find(needle)
    if index < 0:
        fail(f"missing expected source text: {needle!r}")
    return text.count("\n", 0, index) + 1


def letterbox_span(anchor_y: float, position_scale: float, position_offset: float, height: float, view_h: float):
    """Return the top and bottom pixel edges of a bar.

    Roblox places the AnchorPoint at Position. With IgnoreGuiInset the ScreenGui
    origin is the top-left of the viewport.
    """
    anchor_pixel = position_scale * view_h + position_offset
    top = anchor_pixel - anchor_y * height
    bottom = top + height
    return top, bottom


def check_qa03_003() -> None:
    if "bottom.AnchorPoint = Vector2.new(0, 1)" not in CUTSCENE:
        fail("QA03-003 no longer reproduces: bottom letterbox AnchorPoint changed")
    shown = 'local bottomGoal = if shown then UDim2.new(0, 0, 1, -layout.bottomBar.h) else UDim2.new(0, 0, 1, 0)'
    if shown not in CUTSCENE:
        fail("QA03-003 no longer reproduces: bottom letterbox shown/hidden goals changed")

    view_h = 720.0
    bar_h = 72.0
    # Current source: AnchorPoint (0, 1), shown goal (1, -barH), hidden goal (1, 0).
    shown_top, shown_bottom = letterbox_span(1.0, 1.0, -bar_h, bar_h, view_h)
    hidden_top, hidden_bottom = letterbox_span(1.0, 1.0, 0.0, bar_h, view_h)
    # Correct pairing for AnchorPoint (0, 1): shown at (1, 0), hidden at (1, barH).
    correct_shown = letterbox_span(1.0, 1.0, 0.0, bar_h, view_h)
    correct_hidden = letterbox_span(1.0, 1.0, bar_h, bar_h, view_h)

    if (shown_top, shown_bottom) == correct_shown:
        fail("QA03-003 no longer reproduces: shown goal now sits on the bottom edge")
    if shown_bottom != view_h - bar_h:
        fail(f"QA03-003: shown bar bottom edge is {shown_bottom}, expected {view_h - bar_h}")
    if shown_top != view_h - 2 * bar_h:
        fail(f"QA03-003: shown bar top edge is {shown_top}, expected {view_h - 2 * bar_h}")
    if (hidden_top, hidden_bottom) != correct_shown:
        fail("QA03-003: hidden goal no longer occupies the correct shown slot")
    if hidden_bottom <= view_h and hidden_top >= 0:
        # Hidden goal currently leaves the bar on screen, which is the swap.
        pass
    else:
        fail("QA03-003: hidden goal is no longer on-screen")
    if correct_hidden[0] < view_h:
        fail("QA03-003 math helper is wrong: corrected hidden goal should sit below the viewport")

    # Default AnchorPoint (0, 0) would have made the current goals correct.
    default_shown = letterbox_span(0.0, 1.0, -bar_h, bar_h, view_h)
    default_hidden = letterbox_span(0.0, 1.0, 0.0, bar_h, view_h)
    if default_shown != (view_h - bar_h, view_h):
        fail("QA03-003 math helper is wrong for default shown placement")
    if default_hidden[0] != view_h:
        fail("QA03-003 math helper is wrong for default hidden placement")

    anchor_line = line_of(CUTSCENE, "bottom.AnchorPoint = Vector2.new(0, 1)")
    goal_line = line_of(CUTSCENE, "local bottomGoal = if shown then")
    print(
        "QA03-003 CONFIRMED: CutsceneOverlay.luau:"
        f"{anchor_line} sets bottom AnchorPoint (0, 1); line {goal_line} uses "
        f"shown y={view_h - bar_h:.0f} which places the 720p bar at "
        f"[{shown_top:.0f}, {shown_bottom:.0f}] instead of [{correct_shown[0]:.0f}, {correct_shown[1]:.0f}], "
        f"and hidden y={view_h:.0f} which paints the shown slot [{hidden_top:.0f}, {hidden_bottom:.0f}]"
    )


def skip_build_block(source: str) -> str:
    start = source.find('skip.Name = "Skip"')
    if start < 0:
        fail("QA03-004: Skip TextButton construction is missing")
    end = source.find("skipButton = skip", start)
    if end < 0:
        fail("QA03-004: skipButton assignment is missing")
    return source[start:end]


def check_qa03_004() -> None:
    if 'local skip = Instance.new("TextButton")' not in CUTSCENE:
        fail("QA03-004: Skip is no longer a TextButton")
    block = skip_build_block(CUTSCENE)
    if "skip.Text = CutsceneOverlay.copy.skipWord" not in block:
        fail("QA03-004: Skip TextButton no longer renders skipWord on itself")
    if 'Theme.applyVerticalGradient(skip, "crimson", "crimsonDeep")' not in block:
        fail("QA03-004 no longer reproduces: Skip TextButton no longer receives the vertical gradient")
    if "Instance.new(\"Frame\")" in block:
        fail("QA03-004: Skip construction now creates a child Frame; re-check gradient parenting")
    if "gradient.Parent = parent" not in THEME:
        fail("QA03-004: Theme.applyVerticalGradient no longer parents the UIGradient to its argument")
    if not re.search(r"function Theme\.applyVerticalGradient\(parent: Instance", THEME):
        fail("QA03-004: Theme.applyVerticalGradient signature changed")
    skip_line = line_of(CUTSCENE, 'local skip = Instance.new("TextButton")')
    text_line = line_of(CUTSCENE, "skip.Text = CutsceneOverlay.copy.skipWord")
    gradient_line = line_of(CUTSCENE, 'Theme.applyVerticalGradient(skip, "crimson", "crimsonDeep")')
    print(
        "QA03-004 CONFIRMED: CutsceneOverlay.luau:"
        f"{skip_line} builds a TextButton, line {text_line} sets its Text, and "
        f"line {gradient_line} parents a UIGradient to that same TextButton"
    )


def main() -> int:
    check_qa03_003()
    check_qa03_004()
    print("QA-03 cutscene baseline checks passed")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        print(f"QA-03 cutscene baseline checks failed: {error}", file=sys.stderr)
        raise SystemExit(1)
