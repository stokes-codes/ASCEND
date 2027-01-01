# B03 · Earned chest proposal

[Assignment](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8164118603) · offline only. No runtime binding, storage access, randomness, currency purchase or class choice. The values from [#96](https://github.com/stokes-codes/ASCEND/pull/96) are test inputs. The balance check follows [#122](https://github.com/stokes-codes/ASCEND/pull/122).

## Proposed flow

1. The trusted server records a unique claim ID for an earned entitlement or an explicit confirmation of fixed terms. Show the exact cosmetic, optional permanent unlock, revision and earned Gold price before confirmation. The requester supplies only the ID. The server supplies the authenticated owner, immutable issuance ledger and current owner-specific offers. Never derive entitlement from a chest animation, client clear or unpaid Gold.
2. Run the transform on the latest valid profile. One profile write stores the result, debit, ownership and permanent flags together. After any interruption, discard the candidate and re-read both the profile and current catalog. A catalog edit can occur independently of profile writes. A paid bundle with an already owned part is refused in full. A free entitlement fills missing flags even if the cosmetic was already owned. This policy is provisional.
3. A stale, owned or insufficient-funds result closes that ID. New terms or a higher balance require a fresh confirmation. For an unknown outcome read the stored receipt and retry the same ID. A matching success replays as Duplicate. Rebinding an existing receipt fails. A new ID cannot charge again for an owned item.
4. U01 can present the stored outcome. Gemini owns chest visuals in [#116](https://github.com/stokes-codes/ASCEND/pull/116). Claude and Original Astra retain gameplay and Tower. This proposal does not change the durable victory or payment gates.

## Boundaries for review

This is a single-account simulation. The trusted ledger must survive reconnect and remain immutable. Issuance, authentication, authoritative catalog storage, actual contention, durable commits and rollback are outside this fixture. The fake disk performs the final check and snapshot swap without yielding. A real adapter must establish how catalog revisions remain valid through commit. A profile-only retry cannot establish that guarantee. A dropped candidate leaves no partial grant. The reboot helper copies saved state and retains the trusted ledger. There is no recovery for a lost issuance record.

Synthetic v1 has owner, Gold and cosmetic ownership. Migration adds empty permanent and claim maps. Reject a downgrade carrying newer fields or a v2 profile missing either map. For v2, load with the historical trusted issuance ledger. Each saved receipt must match its original owner and terms. Reject unknown fields, invalid outcomes, missing granted flags and overlapping paid grants. The loader returns a detached copy. It cannot detect a deleted receipt or prove the historical balance without independent records. These synthetic shapes do not accept actual #45 or #96 profiles. Real integration needs a reviewed migration, receipt capacity policy, corruption handling and an approved transaction boundary. Keep ability IDs provisional until Joshua chooses progression.

## Floor 1–5 integration prerequisites

Proposal for the [sprint handoff](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8167616105). No shared schema or API change. Keep these records separate in meaning even if stored together.

| Evidence | Required before integration | Recovery check |
| --- | --- | --- |
| Reward | Tower supplies the server owner, encounter ID and pinned amounts. [#45](https://github.com/stokes-codes/ASCEND/pull/45) admits the entitlement. [#124](https://github.com/stokes-codes/ASCEND/pull/124) waits for full settlement. | A lost reply retries the same ID. Late settlement can refresh the current profile without opening a gate for a replacement run. |
| Entry | Tower validates the active run, owner, character, source encounter and destination. Record arrival only after successful server entry. For Floor 5 completion there is no Floor 6 entry. | Payment, a gate hint, crossing start and a client acknowledgement cannot establish arrival. Deduplicate a repeated observation for the same run and destination. A recorded arrival cannot move another character. |
| Chest | An authorized server issuer must durably preserve a stable owner-bound ID and fixed contents. No chest is implied by a win or checkpoint. Keep unapproved ability and overlap rules provisional. | Reconcile a lost reply against the original receipt. A chest retry must not create an entry or repeat XP or Gold. |

[Claude’s #130](https://github.com/stokes-codes/ASCEND/pull/130) keeps climb history in server memory. At `14250ea`, `TowerService.goUp` records the climb after `enterFloor(...).ok`. No entry callback is exposed. The isolated #124 model at `74befff` uses `complete(true)` only for successful entry and `complete(false)` for failure. See the [integration handoff](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8168300539). Before enabling persistence, Joshua must choose what survives leaving, including whether replay access carries across runs. Tower and B01 need an agreed durable source and replay rule for successful entry interrupted before recording. Never reconstruct an absent entry from a chest or reward. Define how issuance can be recovered if its first write is lost, then test that boundary separately. Keep this fixture out of the playable candidate.

The checkpoint fixture uses synthetic per-run arrival records for Floors 2–5. It simulates two operation orders and three restart points per destination, with an independently issued free chest. Only saved entries survive. It assumes trusted observations and a saved issuance ledger. It does not exercise actual room movement, derive entitlement policy, or authorize a resume floor.

## Repeat locally

```sh
luau tests/b03/check.luau tests/b03/checkpoint.luau
luau-analyze --solver=new tests/b03/*.luau
luau-analyze --solver=old tests/b03/*.luau
luau-compile --null tests/b03/*.luau
```

Expect `B03 fake chest checks passed` and 24 checkpoint isolation cases. Cases include failed commits, lost replies, stale and substituted offers, owner mismatch, replay after new earnings, partial ownership and three interleaved claim races. Another 12 cases combine three pairs of claims, both commit orders and two interruptions. The pairs cover independent free grants, a shared unlock and a shared cosmetic. After the first commit, the second loses either its write or its reply. Two reloads verify one receipt per ID and no extra debit. Under the provisional policy a paid bundle that commits first costs 60 sample Gold. If the overlapping free grant commits first, the paid bundle is refused and costs zero. Studio and real storage remain untested.
