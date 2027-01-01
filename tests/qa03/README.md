# QA-03 isolated regression checks

These checks live only under `tests/qa03/`. They read developer-owned source
and do not import Roblox Studio.

From the repository root:

```sh
python3 tests/qa03/run.py
```

Each file can also run on its own:

```sh
python3 tests/qa03/check_audio.py
python3 tests/qa03/check_cutscene.py
python3 tests/qa03/check_progression.py
python3 tests/qa03/check_flourish.py
```

## What the baseline asserts

On `main` at `c1947ef` the suite **passes** when each confirmed defect is still
present and the recorded source facts still match. That is a characterization
baseline: the checks fail if a finding can no longer be reproduced, so the
audit log can be updated after an owner lands a fix.

| Check | Finding |
|---|---|
| `check_audio.py` | QA03-001 shop button leak; QA03-002 missing swing routing |
| `check_cutscene.py` | QA03-003 bottom letterbox math; QA03-004 Skip `UIGradient` on the `TextButton` |
| `check_progression.py` | QA03-005 memory-only `DataService` and inactive server boot |
| `check_flourish.py` | QA03-006 unknown status falls back to Relic; Slice 0 publishes no statuses |

These commands do not play audio, draw the overlay, or restart a server.
Roblox Studio is out of scope for this folder.
