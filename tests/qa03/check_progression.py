"""QA03-005 static check: memory-only profiles and inactive live boot."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
DATA = (ROOT / "src/server/Data/DataService.luau").read_text()
BOOT = (ROOT / "src/server/Bootstrap.server.luau").read_text()
TOWER = (ROOT / "src/server/Tower/TowerService.luau").read_text()


def fail(message: str) -> None:
    raise AssertionError(message)


def line_of(text: str, needle: str) -> int:
    index = text.find(needle)
    if index < 0:
        fail(f"missing expected source text: {needle!r}")
    return text.count("\n", 0, index) + 1


def check_qa03_005() -> None:
    marker = "Memory only: a server restart loses everything. Durable storage is still open in B01."
    if marker not in DATA:
        fail("QA03-005 no longer reproduces: DataService memory-only comment changed")
    if "local records: { [number]: Record } = {}" not in DATA:
        fail("QA03-005: DataService no longer keeps profiles in a memory table")
    if "DataStore" in DATA or "GetAsync" in DATA or "SetAsync" in DATA:
        fail("QA03-005 no longer reproduces: DataService now mentions DataStore APIs")
    if "Lifecycle.boot({})" not in BOOT:
        fail("QA03-005: server Bootstrap no longer boots an empty service list")
    if "Only a server shutdown can." not in TOWER:
        fail("QA03-005: TowerService no longer documents that only shutdown loses owed rewards")
    data_line = line_of(DATA, marker)
    boot_line = line_of(BOOT, "Lifecycle.boot({})")
    print(
        "QA03-005 CONFIRMED: DataService.luau:"
        f"{data_line} is memory-only; Bootstrap.server.luau:{boot_line} still calls Lifecycle.boot({{}})"
    )


def main() -> int:
    check_qa03_005()
    print("QA-03 progression baseline checks passed")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except AssertionError as error:
        print(f"QA-03 progression baseline checks failed: {error}", file=sys.stderr)
        raise SystemExit(1)
