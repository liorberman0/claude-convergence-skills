# Convergence trajectory and health metrics (plan flavor)

## What to track each round

Per round, log to `DEVIATIONS-FROM-REVIEW-Rn.md`:

- **Total catches** — disagreements (JOB 1) + coverage gaps (JOB 2)
- **HIGH severity count** — discriminating signal for whether plan-correctness bugs persist
- **Disagreements vs coverage-gaps split** — high disagreements = the plan still has step-ordering / verify-gate / threat-model issues; high coverage-gaps = the reviewer is finding patterns/incidents/holes the planner missed
- **JOB 2 yield breakdown** — codebase patterns / prior incidents / threat-model holes / git-log lessons (each round, count by source)
- **Tasks flagged for plan-quality table changes** — drift signal

## Healthy convergence pattern (plan flavor)

A plan's convergence trajectory typically resembles its research-flavor sibling but with a slightly different shape:

| Round | Total | HIGH | Notes |
|-------|------:|-----:|-------|
| R1 | 8-15 | 2-5 | Cleanup of R0 plan-quality issues (vague verify-gates, missing dependencies, threat-model gaps, missing anti-bug references to prior incidents) |
| R2 | 5-10 | 0-1 | First HIGH-clean round; reviewer's JOB 2 starts surfacing codebase patterns the planner missed |
| R3 | 3-6 | 0 | Each new finding from JOB 2 is concrete and actionable |
| R4 | 1-4 | 0 | Trajectory shrinks; remaining findings are documentation-precision or Phase-2-only forward-pointers |
| R5+ | 0-2 | 0 | Eventual ZERO verdict |

Plans tend to converge faster than research foundations because:
- Plan content is project-internal (codebase + intel + git-log) — JOB 2 well is finite and well-bounded; once the reviewer has surfaced the relevant prior incidents and codebase patterns, there isn't much new to find
- Plan correctness is locally verifiable (does this task have a verify-gate? are dependencies declared?) — drafter can integrate cleanly without a primary-source round-trip per catch
- Threat-model holes are enumerable — once the obvious ones are listed, the long tail is small

A plan that takes more than 5-6 rounds to converge usually has either (a) too-large scope for one PLAN.md, or (b) operator/drafter disagreement on what level of detail the plan needs to lock down.

## Unhealthy patterns and what to do

### Pattern A: HIGH severity reappears after R3+

Symptoms: R3 had 0 HIGH. R4 has 2 HIGH.

Cause: drafter introduced new plan-correctness errors during integration. Common when batch-applying many edits without re-checking dependency graph or verify-gates.

Action: HALT and audit. Run a manual diff between v(N-1) and v(N) and identify every new task or dependency change. Re-verify each.

### Pattern B: JOB 2 yield drops to zero before convergence

Symptoms: R3, R4, R5 each return only JOB 1 disagreements; no new codebase patterns / prior incidents / threat-model holes.

Two possible explanations:
1. **Genuine saturation** — the reviewer has found everything reachable from the current artifact + intel. Convergence is near.
2. **Reviewer fatigue** — the reviewer is settling for plan-critique-only because JOB 2 search is harder.

Action: dispatch one round with `--gemini` (or another cross-vendor reviewer). If Gemini returns substantive JOB 2 yield, the original reviewer was fatiguing. If Gemini also returns nothing, JOB 2 saturation is genuine.

### Pattern C: Catches not shrinking across 3+ rounds

Symptoms: R3 has 8 catches, R4 has 9, R5 has 7. No clear shrinking direction.

Cause options:
- **Plan scope too large** — a plan that covers too many tasks generates too many catches per round; consider splitting into multiple smaller plans
- **Drafter not integrating well** — Opus is making cosmetic changes that don't address the root issue; re-read each round's DEVIATIONS doc to spot drift
- **Reviewer fixation on a class of issue** — e.g., the reviewer keeps re-litigating verify-gate phrasing on every task; push back via DEVIATIONS once the verify-gates are concrete-enough

Action: escalate to operator. Show the per-round catch list grouped by category. Ask whether to (a) accept the residual as flagged-but-locked, (b) split the plan, or (c) relax the bar (zero HIGH instead of zero ANY — at which point switching to `gsd-plan-review-convergence` is also valid).

### Pattern D: ZERO_DISAGREEMENTS verdict on R1 or R2

Symptoms: First or second round returns convergence.

Cause options:
- **Plan is genuinely trivial** — short, mechanical, no novel patterns. Verdict is real.
- **Rubber-stamping** — reviewer didn't actually do JOB 2 (no codebase grep, no intel reads).
- **Under-rigorous prompt** — the JOB 2 mandate or codebase-evidence-requirement didn't make it into the dispatch prompt.

Action: verify by:
1. Reading the review for actual file:line citations from the codebase (if the review only quotes back what's in the PLAN itself, JOB 2 was skipped)
2. Counting the JOB 2 yield breakdown (codebase / incidents / threats / git-log) — genuine review touches at least 2 of these categories
3. Re-dispatching once with stricter wording in the prompt; if R(N+1) still returns ZERO with substantive JOB 2 evidence, it's real

### Pattern E: Soft-converge after zero-MED milestone

Symptoms: R5 returns 0 HIGH + 0 MED + N LOW catches, where the LOWs are documentation-precision (consistent task-numbering, exact file paths, citation hygiene). Reviewer's own framing is "not plan-correctness disagreements."

Action: this is the soft-converge signal. Per the strict bar default, dispatch one more round to verify the LOWs were integrated cleanly. If round N+2 returns ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS or another small set of LOW-only catches, operator may legitimately soft-converge. Document the soft-converge in DEVIATIONS-FROM-REVIEW-Rn.md with explicit residual-catch list and rationale.

This is exactly what happened in the Phase 100 SPX vol research convergence (R11 saturation signal: zero coverage gaps + zero MED + only citation-date hygiene LOWs → operator soft-converged at v12). Same pattern applies for plans.

## When to declare convergence

Convergence is reached when the reviewer returns `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` AND the drafter agrees on independent verification (same discipline as every prior round — verify the reviewer's "nothing left to add" verdict by spot-checking that the plan does indeed handle known major risks for the phase type).

If the trajectory is approaching zero but never quite hits it after 5-7 rounds, the operator can declare a "soft convergence" at zero-HIGH-zero-MED (LOW residuals accepted with documented rationale). The cleaner soft-converge signal is the saturation pattern from Pattern E above — JOB 2 yield drops to zero AND the residual disagreements are pure documentation-precision.

## Convergence trajectory belongs in the document itself

Maintain a "Convergence sign-off" table inside PLAN.md (in the §sources or §appendix area). After each round, add a row with:

| Round | Reviewer | Status | Date | Catches at any severity |
|-------|----------|--------|------|-------------------------|
| 0 | Opus | draft v1 | YYYY-MM-DD | N/A |
| 1 | Reviewer ({flavor}) | reviewed v1 | YYYY-MM-DD | 12 (3 HIGH, 5 MED, 4 LOW) |
| 2 | Opus (independent verification) | drafted v2 | YYYY-MM-DD | N/A |
| ... | ... | ... | ... | ... |
| FINAL | Opus + Reviewer | both signed | YYYY-MM-DD | 0 |

This is the audit trail any future reader (including the executor at `/gsd-execute-phase` time) needs to trust the plan.
