"""Static, solver-hygiene, Rojo boundary, and optional headless Luau checks for VFX-01 P2."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
ENV_DIR = ROOT / "src/client/VFX/Environment"
ENV_TEST = ROOT / "tests/vfx_environment.luau"

FILES = (ENV_DIR / "Specs.luau", ENV_DIR / "Renderer.luau", ENV_TEST)
FORBIDDEN_IN_PURE = (
    "Instance.new",
    "game:GetService",
    "Workspace",
    "Color3.",
    "Vector3.",
    "CFrame.",
    "TweenService",
    "RunService",
    "GuiService",
)


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def check_files() -> None:
    union_key_re = re.compile(r"\{\s*\[\s*(?:QualityPreset|PowerKind|EnvironmentZone)\s*\]\s*:")
    frozen_return_re = re.compile(r"^\s*return\s+table\.freeze\(")

    for path in FILES:
        if not path.is_file():
            fail(f"Missing expected file: {path.relative_to(ROOT)}")
        lines = path.read_text(encoding="utf-8").splitlines()
        if not lines or lines[0].strip() != "--!strict":
            fail(f"{path.relative_to(ROOT)} must start with --!strict")
        for lineno, line in enumerate(lines, start=1):
            code = line.split("--", 1)[0]
            if "rbxassetid://" in code and path != ENV_TEST:
                fail(f"{path.relative_to(ROOT)}:{lineno} references unauthorized rbxassetid://")
            if path != ENV_TEST:
                if union_key_re.search(code):
                    fail(f"{path.relative_to(ROOT)}:{lineno} uses union-key map type rejected by legacy solver")
                if frozen_return_re.search(code):
                    fail(f"{path.relative_to(ROOT)}:{lineno} returns table.freeze(...) directly")

    specs_text = (ENV_DIR / "Specs.luau").read_text(encoding="utf-8")
    for lineno, line in enumerate(specs_text.splitlines(), start=1):
        code = line.split("--", 1)[0]
        for token in FORBIDDEN_IN_PURE:
            if token in code:
                fail(f"Pure module Specs.luau:{lineno} must not reference Roblox API {token!r}")


def check_delimiters() -> None:
    for path in FILES:
        src = path.read_text(encoding="utf-8")
        cleaned = "\n".join(
            re.sub(r'`(?:\\.|[^`\\])*`', '``',
            re.sub(r"'(?:\\.|[^'\\])*'", "''",
            re.sub(r'"(?:\\.|[^"\\])*"', '""', line))).split("--", 1)[0]
            for line in src.splitlines()
        )
        for opener, closer in (("(", ")"), ("{", "}"), ("[", "]")):
            if cleaned.count(opener) != cleaned.count(closer):
                fail(f"Mismatched {opener}{closer} in {path.relative_to(ROOT)}")


def check_rojo_sourcemap() -> None:
    raw = subprocess.check_output(["rojo", "sourcemap"], cwd=ROOT, text=True)
    tree = json.loads(raw)
    found: dict[str, str] = {}

    def walk(node: dict, path: tuple[str, ...] = ()) -> None:
        current = (*path, node["name"])
        for fp in node.get("filePaths", []):
            if fp.startswith("src/client/VFX/Environment/"):
                found[fp] = "/".join(current)
        for child in node.get("children", []):
            walk(child, current)

    walk(tree)
    for name in ("Specs.luau", "Renderer.luau"):
        rel = f"src/client/VFX/Environment/{name}"
        if rel not in found:
            fail(f"{rel} missing from Rojo sourcemap")
        if not found[rel].startswith("ASCEND/StarterPlayer/StarterPlayerScripts/ASCEND/VFX/Environment/"):
            fail(f"{rel} mapped to unexpected Rojo path: {found[rel]}")


def run_optional_luau() -> None:
    luau_bin = shutil.which("luau")
    if luau_bin:
        subprocess.run([luau_bin, str(ENV_TEST)], cwd=ROOT, check=True)
    else:
        print("NOTE: 'luau' CLI not found on PATH; skipped executing tests/vfx_environment.luau.")


def main() -> None:
    check_files()
    check_delimiters()
    check_rojo_sourcemap()
    print("Environment VFX static, solver-hygiene, delimiter, and Rojo sourcemap checks passed")
    run_optional_luau()


if __name__ == "__main__":
    main()
