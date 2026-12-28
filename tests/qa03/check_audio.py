"""QA03-001 and QA03-002 static checks. No Roblox Studio, no Sound playback."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
AUDIO = (ROOT / "src/client/Controllers/AudioController.luau").read_text()
SLICE = (ROOT / "src/client/Controllers/Slice0UI.luau").read_text()
ROUTER = (ROOT / "src/client/Audio/Router.luau").read_text()
COMBAT = (ROOT / "src/client/Controllers/CombatController.luau").read_text()


def fail(message: str) -> None:
    raise AssertionError(message)


def line_of(text: str, needle: str) -> int:
    index = text.find(needle)
    if index < 0:
        fail(f"missing expected source text: {needle!r}")
    return text.count("\n", 0, index) + 1


def bind_button_body(source: str) -> str:
    start = source.find("local function bindButton(button: GuiButton)")
    if start < 0:
        fail("AudioController.bindButton is missing")
    end = source.find("local function bindPanel", start)
    if end < 0:
        fail("AudioController.bindPanel no longer follows bindButton")
    return source[start:end]


def check_qa03_001() -> None:
    body = bind_button_body(AUDIO)
    if "Destroying" in body:
        fail("QA03-001 no longer reproduces: bindButton now mentions Destroying")
    if "boundButtons[button] = true" not in body:
        fail("QA03-001: bindButton no longer records the button in boundButtons")
    if body.count("track(") < 3:
        fail("QA03-001: bindButton no longer tracks three connections")
    if "MouseEnter:Connect" not in body or "SelectionGained:Connect" not in body or "Activated:Connect" not in body:
        fail("QA03-001: bindButton connection set changed")
    if "boundButtons[button] = nil" in AUDIO:
        fail("QA03-001 no longer reproduces: boundButtons entries are cleared")
    if "local function clearShopCards()" not in SLICE:
        fail("QA03-001: Slice0UI.clearShopCards is missing")
    if "child:Destroy()" not in SLICE:
        fail("QA03-001: shop cards are no longer destroyed on rebuild")
    if "card.Parent = shopCards" not in SLICE:
        fail("QA03-001: shop cards are no longer parented into shopCards")
    bind_line = line_of(AUDIO, "local function bindButton(button: GuiButton)")
    destroy_line = line_of(SLICE, "local function clearShopCards()")
    print(
        "QA03-001 CONFIRMED: bindButton at AudioController.luau:"
        f"{bind_line} tracks connections and boundButtons with no Destroying cleanup; "
        f"Slice0UI.luau:{destroy_line} destroys rebuilt shop cards"
    )


def check_qa03_002() -> None:
    input_start = AUDIO.find("UserInputService.InputBegan:Connect")
    if input_start < 0:
        fail("QA03-002: AudioController no longer listens to InputBegan")
    input_block = AUDIO[input_start : input_start + 700]
    if 'MouseButton1 then "Basic"' not in input_block:
        fail("QA03-002: AudioController InputBegan no longer maps MouseButton1 to Basic")
    if "LocalAction" not in input_block:
        fail("QA03-002: AudioController InputBegan no longer dispatches LocalAction")
    if "Touch" in input_block:
        fail("QA03-002 no longer reproduces: AudioController InputBegan now mentions Touch")
    if "controls.press(actionId)" not in SLICE:
        fail("QA03-002: Slice0UI no longer sends touch/HUD presses through controls.press")
    if "sendAction(actionId)" not in SLICE:
        fail("QA03-002: Slice0UI combat buttons no longer call sendAction")
    if "local function onLocalAction" not in ROUTER:
        fail("QA03-002: Router.onLocalAction is missing")
    if 'tryPlay(state, result, "BasicSwing"' not in ROUTER:
        fail("QA03-002: Router no longer plays BasicSwing from LocalAction")
    if "local due = ActionGate.step(gate, now)" not in COMBAT:
        fail("QA03-002: CombatController no longer sends held/queued attacks from ActionGate.step")
    if "ActionGate.hold(gate, true)" not in COMBAT:
        fail("QA03-002: CombatController no longer holds Basic from InputBegan")
    if "LocalAction" in COMBAT:
        fail("QA03-002 no longer reproduces: CombatController now emits LocalAction")
    audio_line = line_of(AUDIO, "UserInputService.InputBegan:Connect")
    slice_line = line_of(SLICE, "controls.press(actionId)")
    step_line = line_of(COMBAT, "local due = ActionGate.step(gate, now)")
    print(
        "QA03-002 CONFIRMED: swing cues still come from AudioController.luau:"
        f"{audio_line} InputBegan; Slice0UI.luau:{slice_line} press() and "
        f"CombatController.luau:{step_line} ActionGate.step never dispatch LocalAction"
    )


def main() -> int:
    check_qa03_001()
    check_qa03_002()
    print("QA-03 audio baseline checks passed")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        print(f"QA-03 audio baseline checks failed: {error}", file=sys.stderr)
        raise SystemExit(1)
