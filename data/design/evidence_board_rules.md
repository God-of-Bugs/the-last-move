# Evidence board — rules you can prototype (GDD v0.2 §5)

Source: GDD v0.2 Section 5 + the audited repo state at `God-of-Bugs/the-last-move`
(HEAD `9bea6c0`, 2026-11-29). Status of each rule is marked against the code.

## What is already built (verified in code)

- Each clue is a card (`scripts/ui/evidence_board.gd` + `data/evidence/*.tres`).
  Click one card, click a second card, the link is evaluated.
- A theory needs exactly 2 linked clues. 3 canonical deductions exist:
  - `blackout_11_seconds` + `vault_alarm_missing` → THE BLACKOUT WAS DELIBERATE
  - `cleaner_pattern` + `cleaner_absent` → THE 2:17 PATTERN WAS PREPARATION
  - `cleaner_pattern` + `dead_identity` → THE CLEANER WAS A FALSE IDENTITY
- Solving all 3 unlocks the master theory
  (THE ROBBERY WAS PREPARED FROM INSIDE THE RESERVE), which triggers the
  ZERO First Contact sequence.
- The board separates facts from theories in practice: the Case Log
  (`scripts/ui/case_log.gd`) holds confirmed facts; the board holds theories.
- Non-canonical links are never called "wrong": they return a
  "TENTATIVE OBSERVATION" with in-fiction reasoning
  (`DeductionManager._generate_tentative_reasoning`).

## What was missing — and what this patch adds

### 1. Wrong theories had no consequence (GDD v0.2 §5: "consequences, not failure screens")

Before: every non-canonical link was free. A player could click every pair
with zero cost, which makes the board a brute-force puzzle instead of a
deduction.

After (patched `scripts/investigation/deduction_manager.gd`):
- `WRONG_THEORY_COSTS` table maps a sorted evidence pair to a cost.
- `evaluate_connection()` now returns `cost_id` / `cost_text` alongside
  the tentative result when the pair matches, and emits
  `wrong_theory_accepted(pair, cost_id, cost_text)`.
- Patched `scripts/ui/evidence_board.gd` shows it: headline becomes
  "THEORY ACCEPTED — WITH A COST" and the cost text is appended.
- The first cost, matching the GDD example:
  - Pair `cleaner_absent` + `vault_alarm_missing` (the "blame the guard"
    theory) → cost `guard_detained`: "Rana detains the night guard on
    Aarav's theory. The service level loses its one friendly warning —
    stealth gets harder, not failed."

Done in Patch 3 (2026-11-29, `~/workspace/the-last-move-work/repo-patch-3-guard-detained/`):
the gameplay effect is now hooked in `scripts/stealth/guard_manager.gd` —
it connects to `wrong_theory_accepted` and, when `cost_id ==
"guard_detained"`, hides the ExteriorGuard (the friendly night guard) and
disables his interaction, so his greeting/warning can no longer fire, and
shows an Aarav line on entering the service level. The service Guard is
untouched and the ExteriorGuard is never made hostile. See
`GUARD_DETAINED_GUIDE.md` in the Patch 3 folder for the apply steps,
the playtest check, and the one honest timing limitation (a greeting
already heard before the wrong theory was linked cannot be un-heard).

The other two GDD examples belong to later chapters and are NOT in this
patch (no Ch. 5 / Ch. 7 code exists yet):
- Wrong civilian accused in Ch. 5 → Vex escapes; one later witness refuses help.
- Trusting Rana with the Ledger location in Ch. 7 → evidence seizure scene.

### 2. Optional evidence had no layer (GDD v0.2 §4 + §10: optional evidence feeds Checkmate)

Before: `EvidenceData.category` existed (default `"primary"`) but was never
used. `InvestigationManager` hardcoded exactly 5 primary paths, and
`is_complete` fired when all 5 were collected — an optional 6th clue would
have broken completion.

After (patched `scripts/investigation/investigation_manager.gd`):
- Separate optional registry: `optional_registry`, `optional_collected_ids`,
  signal `optional_evidence_discovered(evidence)`.
- `discover_evidence()` accepts optional ids without touching the primary
  5-clue completion logic. Getters: `get_optional_total_count()`,
  `get_optional_collected_count()`, `is_optional_discovered(id)`.
- New optional evidence (this patch):
  `data/evidence/archive_0714_reference.tres` — "0714 Cross-Reference
  Stamp", found at the Security Office Archive Terminal. It is the Ch. 1
  plant for the Ch. 7 payoff (the dead cleaner was a 0714 witness).
- `DecisionTracker.optional_completion()` reads these counts for the
  Checkmate unlock (threshold 0.75).

### 3. Rules for the Week 2 prototype (from GDD, unchanged)

- One "I figured it out" moment is the MVP success test: the cleaner
  deduction must be solvable from the 5 critical clues alone, with no
  optional clue required. (True in the repo: the 3 canonical deductions
  use only primary evidence.)
- Never free text: theories are confirmed from a short list of statements.
  (Current UI confirms by linking; the theory statement is the deduction's
  `theory_text` shown on solve — keep it that way.)
- Correct links lock with a clear sound. (Not verified in the audit:
  no board sound hook was found in `evidence_board.gd` — add a click/lock
  SFX in the Week 2 pass if it is still missing.)
- The board pauses the game while open and is mutually exclusive with the
  Case Log and the navigation map. (Built.)

## Playtest checks for this board (use before calling Week 2 done)

1. A tester can solve all 3 deductions unaided, in 10–14 minutes of play.
2. A tester who links `cleaner_absent` + `vault_alarm_missing` sees the
   guard-detained cost and can explain what changed.
3. A tester who finds the optional 0714 stamp understands it is extra —
   the master theory does not require it.
4. No tester brute-forces all 10 pairs to win: the cost makes at least one
   wrong theory feel meaningful.
