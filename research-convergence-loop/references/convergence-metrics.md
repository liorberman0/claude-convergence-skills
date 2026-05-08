# Convergence trajectory and health metrics

## What to track each round

Per round, log to `DEVIATIONS-FROM-REVIEW-Rn.md`:

- **Total catches** — disagreements (JOB 1) + augmentations (JOB 2)
- **HIGH severity count** — discriminating signal for whether methodology bugs persist
- **Disagreements vs Augmentations split** — a high-augmentation round means GPT-5.5's independent research is finding new literature; a high-disagreement round means the drafter is still introducing errors
- **Citations flagged for status changes** — drift signal (citations getting re-verified or flipped)
- **New papers introduced** — direct measure of JOB 2 yield

## Healthy convergence pattern (SPX vol Phase 100, R1-R6)

| Round | Total | HIGH | Notes |
|-------|------:|-----:|-------|
| R1 | 30 | 11 | Cleanup of R0 fabrications (wrong NBER IDs, fake quantifications, mischaracterized abstracts) |
| R2 | 15 | 0 | First HIGH-clean round; multiple-testing methodology added |
| R3 | 10 | 0 | Methodology-critical: Dew-Becker/Giglio VRP-decline finding |
| R4 | 6 | 0 | Methodology-critical: Albers/Kestner VIX1D overnight-bias caveat |
| R5 | 3 | 0 | Methodology-critical: Cboe SPOTVOL/LTV decomposition |
| R6 | 4 | 0 | Slight tick from genuine new finding (Papagelis/Dotsis overnight-vs-intraday VRP) |
| Expected R7+ | 0-3 | 0 | Eventual ZERO verdict |

Key features of a healthy trajectory:
- Total catches generally shrink across rounds
- HIGH severity falls to zero after R2-R3 and stays there
- Each MED-tier round still surfaces 1-2 genuine new finds via JOB 2 (this is the value-add of independent research, not a regression)
- Eventual ZERO verdict expected within ~6-10 rounds

## Unhealthy patterns and what to do

### Pattern A: Catches not shrinking across 3+ rounds

Symptoms: R3 has 12 catches, R4 has 13, R5 has 11. No clear shrinking direction.

Cause options:
- **Reviewer fixation** — GPT-5.5 keeps relitigating subjective rhetorical choices (push back via DEVIATIONS, don't capitulate)
- **Drafter not integrating well** — Opus is making cosmetic changes that don't address the root issue
- **Topic genuinely contested in the literature** — there is no convergent answer because the field hasn't settled

Action: escalate to operator. Show the per-round catch list. Ask whether to relax the bar (zero HIGH instead of zero ANY), accept the contested points as flagged-but-locked, or pause the project entirely.

### Pattern B: HIGH severity reappears after R3+

Symptoms: R3 had 0 HIGH. R4 has 2 HIGH severity catches.

Cause: drafter introduced new fabrications during integration. Common when batch-applying many edits without verifying the new claims.

Action: HALT and audit. Run a manual diff between v(N-1) and v(N) and identify every new claim or citation. Verify each against primary sources before continuing.

### Pattern C: ZERO_DISAGREEMENTS verdict on R1 or R2

Symptoms: First or second round returns convergence.

Cause options:
- **Rubber-stamping** — GPT-5.5 didn't actually do the work
- **Under-rigorous prompt** — the dual mandate or zero-tolerance framing didn't make it into the prompt
- **Document is genuinely trivial** — extremely short or topic-narrow research foundation

Action: verify by:
1. Reading the review for actual primary-source URLs cited (if the review only references RESEARCH.md back at itself, it's rubber-stamping)
2. Checking citation count in the review (genuine review touches >10 citations)
3. Re-dispatching once more with stricter wording in the prompt; if R(N+1) still returns ZERO with substantive verification, it's real

### Pattern D: Augmentations dominate but disagreements stay high

Symptoms: R5 has 2 disagreements + 8 augmentations.

This is actually fine and healthy. It means GPT-5.5 is doing JOB 2 (independent research) effectively while drafter has converged on fact-checking. The augmentations are net-new value, not regression. Continue normally.

## When to declare convergence

Convergence is reached when GPT-5.5 returns `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` AND the drafter agrees on independent verification (same discipline as every prior round — verify the reviewer's "nothing left to add" verdict by spot-checking that the document does indeed address known major findings in the field).

If the trajectory is approaching zero but never quite hits it after 8-10 rounds, the operator can declare a "soft convergence" at zero-HIGH (instead of zero-ANY). Document the soft convergence in DEVIATIONS-FROM-REVIEW-Rn.md with the residual MED/LOW catches explicitly listed and rationale for accepting them.

## Convergence trajectory belongs in the document itself

Maintain a "Convergence sign-off" table inside RESEARCH.md (in the §sources or §appendix area). After each round, add a row with:

| Round | Reviewer | Status | Date | Catches at any severity |
|-------|----------|--------|------|-------------------------|
| 0 | Opus 4.7 | draft v1 | YYYY-MM-DD | N/A |
| 1 | GPT-5.5 (xhigh) | reviewed v1 | YYYY-MM-DD | 30 (11 HIGH, 14 MED, 5 LOW) |
| 2 | Opus 4.7 (independent verification) | drafted v2 | YYYY-MM-DD | N/A |
| ... | ... | ... | ... | ... |
| FINAL | Opus 4.7 + GPT-5.5 | both signed | YYYY-MM-DD | 0 |

This is the audit trail any future reader needs to trust the document.
