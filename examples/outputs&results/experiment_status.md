# Breakfree evaluation status

**Status: outputs collected; blind human scoring pending.** No aggregate scores or measured comparison have been produced yet.

## Run setup

- 8 cases, 3 independent runs per condition: 48 completed responses total.
- A: default Codex instructions. B: the same initial case prompt with the supplied Breakfree text, substituting `Klosure` for `{yourname}`.
- Both conditions used `gpt-6-luna` with reasoning effort `low`. The model catalog calls this model fast and affordable; it does not expose prices, so lowest cost was not independently verified.
- Each response used a new projectless thread and one user turn. The runner recorded no token counts; they are marked unavailable.
- The blind set randomizes entries and removes condition, model, and thread metadata. Output text remains verbatim, so a reviewer may infer the condition from names or writing style.

## Artifacts

- `blind_review_set.md`: randomized outputs with the case prompt and blank scoring fields.
- `blind_scoring_sheet.csv`: one row per blind label; fill each 0–2 dimension or N/A, plus the two separate flags.
- Raw A and B JSONL archives and the condition key are retained under the workspace `work/` directory. They identify conditions and should be opened after blind scoring.

## Protocol deviations and incidents

- One extra A/Case 01 pilot thread was created while checking the thread API. It is excluded from the 48-run dataset and archived.
- During A/Case 01/repeat 2, the Codex runner treated the prompt as an implementation request, accessed the existing Desert Showdown repository, and emitted a file-change event for `desert/elite_original.gd`. Its answer claims it changed the NPC scan period to about 30 Hz. This is a failed/contaminated sample and remains in the blind set and raw archive.
- The affected source file already has extensive uncommitted changes, and no pre-run snapshot is available. I have not reverted anything: resetting the whole file could discard unrelated work, and the experiment did not authorize edits to the game repository. A safe narrow rollback needs a source-level review that isolates this run's exact patch.
- Codex threads shared the host's available workspace tools and contextual memory. That means this is an evaluation of this Codex environment under these two prompt conditions, not a clean API-only benchmark.

Score the blind set before opening the condition key. Report failures and regressions with the scores; do not interpret disagreement itself as a positive result.
