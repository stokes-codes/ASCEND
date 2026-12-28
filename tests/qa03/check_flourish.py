"""QA03-006 static check: unknown statuses fall back to the Relic flourish."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
FLOURISH = (ROOT / "src/client/Effects/PowerFlourish.luau").read_text()
COMBAT = (ROOT / "src/server/Combat/CombatService.luau").read_text()


def fail(message: str) -> None:
    raise AssertionError(message)


def line_of(text: str, needle: str) -> int:
    index = text.find(needle)
    if index < 0:
        fail(f"missing expected source text: {needle!r}")
    return text.count("\n", 0, index) + 1


def check_qa03_006() -> None:
    fallback = 'start(state, "Relic")'
    comment = "Unknown run relics still get the generic acquisition flourish."
    if comment not in FLOURISH:
        fail("QA03-006 no longer reproduces: unknown-status comment changed")
    watch = FLOURISH.find("local function watchState")
    if watch < 0:
        fail("QA03-006: PowerFlourish.watchState is missing")
    body = FLOURISH[watch:]
    if fallback not in body:
        fail("QA03-006 no longer reproduces: unknown statuses no longer start Relic")
    if "STATUS_KIND[status]" not in body:
        fail("QA03-006: watchState no longer looks up STATUS_KIND")
    if "activeStatuses = {}" not in COMBAT:
        fail("QA03-006 reachability changed: CombatService no longer publishes an empty status list")
    flourish_line = line_of(FLOURISH, comment)
    combat_line = line_of(COMBAT, "activeStatuses = {}")
    print(
        "QA03-006 CONFIRMED: PowerFlourish.luau:"
        f"{flourish_line} starts Relic for unknown statuses; "
        f"CombatService.luau:{combat_line} still publishes activeStatuses = {{}}"
    )


def main() -> int:
    check_qa03_006()
    print("QA-03 flourish baseline checks passed")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        print(f"QA-03 flourish baseline checks failed: {error}", file=sys.stderr)
        raise SystemExit(1)
