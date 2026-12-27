# First smoke test
1. From repository root run `rojo build -o ASCEND-test.rbxlx`; check it completes.
2. Run `rojo serve`, connect Studio in a fresh Baseplate, then press Play.
3. Confirm both [ASCEND] startup messages in Output and no errors.
4. Verify ReplicatedStorage.ASCEND.Config, ServerScriptService.ASCEND.Bootstrap and StarterPlayer.StarterPlayerScripts.ASCEND.Bootstrap exist.
5. Stop, restart, and repeat. This is a project smoke test only, not a gameplay test.
