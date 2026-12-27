# First smoke test
1. From repository root run `rojo build -o ASCEND-test.rbxlx`; check it completes.
2. Run `rojo serve`, connect Studio in a fresh Baseplate, then press Play.
3. Confirm both [ASCEND] startup messages in Output and no errors.
4. Verify ReplicatedStorage.ASCEND.Config, ServerScriptService.ASCEND.Bootstrap and StarterPlayer.StarterPlayerScripts.ASCEND.Bootstrap exist.
5. Stop, restart, and repeat. This is a project smoke test only, not a gameplay test.

## Repeatable local checks

From the repository root with Rojo, Python 3 and the Luau CLI on PATH, run:

```sh
python3 tests/check_place.py
rojo sourcemap -o sourcemap.json
luau tests/foundation.luau
luau-analyze src/shared/Config.luau src/shared/Lifecycle.luau tests/foundation.luau
luau-compile --null src/*/*.luau tests/*.luau
```

The Python check builds a temporary place and verifies paths and classes. Luau tests
cover frozen prototype config, empty boot, malformed lists, registration mutation, two-phase ordering and
failure propagation. Compilation does not check Roblox types or execute scripts.

## Studio acceptance

During the smoke test above, check Script Analysis with Roblox types, confirm one
ready log per side per Play session and five floors in the server log. Verify Config,
Types and Lifecycle replicate and ServiceTypes remains server-only. In a disposable
copy with sync disconnected, remove Lifecycle and verify startup fails without a
ready log. Restore the module and repeat the clean boot.

For A02, reject forged amounts, invalid aim, cooldown spam and stale run actions.
Retry one encounter completion and verify exactly one XP and Gold grant, then check
a second player cannot affect the first player's solo run. Verify the test boss ends
the slice without unlocking a checkpoint. These scenarios require future features.
