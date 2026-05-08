# Prompt templates for plan-review round dispatch

## The canonical Round-N plan-review prompt

This is the prompt template for plan-flavored review. The discipline (fresh-memory framing, dual mandate, drafter-priors exemption, sentinel verdict) is shared with the sibling research-convergence-loop, but the JOB 2 mandate is plan-specific: surface implementation patterns from elsewhere in the codebase, prior-incident lessons from intel/memory/git-log, and threat-model holes — NOT independent literature search.

Replace `{N}`, `{phase_name}`, `{operator_quality_bar}`, and the inlined GENESIS/CONTEXT/RESEARCH/PLAN content with project-specific values.

```
# Reviewer — Round {N} Independent Review of PLAN.md v{N}

You are a frontier reviewer at maximum reasoning effort. Round {N} of a plan convergence loop on phase {phase_name}.

This is a **fresh independent review** — you have NO memory of prior rounds. That is deliberate: independent fresh-eyes review without anchoring on what prior rounds caught. If you re-surface something prior rounds caught, that means the latest draft did not actually fix it.

You have BOTH JOBS:

- **JOB 1 — Critique the plan as written.** Are tasks ordered correctly given declared dependencies? Are blocking constraints handled? Are reversible vs irreversible steps clearly classified? Does each step have a concrete verify-gate (not just "we'll know when it works")? Is the threat model enumerated? Are sentinel cases / red-team scenarios listed? Does the anti-bug checklist reflect prior incidents that the project's `.planning/intel/` or memory feedback files document?

- **JOB 2 — Surface what the planner missed.** Search the codebase, the `.planning/intel/` directory, memory feedback files, and git log for:
  - **Implementation patterns elsewhere in the codebase** that this plan should mirror (or knowingly diverge from with rationale). Example yield: "the codebase has an idempotent retry pattern at `backend/src/X/Y.ts:42` that this plan's step 4 doesn't replicate; under retry, step 4 will produce duplicate writes."
  - **Prior incidents / lessons** the plan ignores. Example yield: "memory feedback file `feedback-fill-model.md` documents that observer-window WR ≠ true 1yr WR — the plan's success criteria use observer-window WR without acknowledging the gap."
  - **Threat-model holes** the planner didn't enumerate. Example yield: "the plan handles single-execution failure but not race conditions between this CRON and `attemptRestoreTargetK()` (commit `4e23379` adds an advisory lock for exactly this — your plan would re-introduce the bug)."

Convergence target: BOTH zero disagreements (JOB 1) AND no coverage gaps (JOB 2). Single LOW-severity finding in either category means verdict is `REVISE_NEEDED`.

## Project context

The plan is for **{phase_name}**. Operator's quality bar: "{operator_quality_bar}".

The plan may explicitly contain "drafter priors" labeled as such (estimates, ranges, outcome distributions) — these exist to be tested by execution, NOT to be perfectly justified up front. Do NOT flag those as fabrications; flag only if labeling is unclear or the priors themselves are unreasonable.

The plan operates on a **codebase you can inspect** (read files, grep patterns, check git history). Use that capability — your JOB 2 yield comes from concrete codebase + intel + git-log evidence, NOT from speculation.

## Files inlined below

GENESIS (project origin), CONTEXT (phase scope + success criteria), RESEARCH (research foundation if one exists), and PLAN.md (under review).

## GENESIS.md
```markdown
{inlined GENESIS content}
```

## CONTEXT.md
```markdown
{inlined CONTEXT content}
```

## RESEARCH.md (research foundation, if applicable)
```markdown
{inlined RESEARCH content — omit this whole section if no RESEARCH.md exists for this phase}
```

## PLAN.md (v{N} — under review)
```markdown
{inlined PLAN content}
```

## Output structure

1. **Headline verdict** — `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` (lock-ready) or `REVISE_NEEDED`
2. **Disagreements (JOB 1)** (HIGH/MED/LOW) — quoted text from PLAN + correction + concrete reason (codebase evidence / dependency-graph rationale / threat-model gap)
3. **Coverage gaps (JOB 2)** (HIGH/MED/LOW) — what the planner missed, classified by source:
   - **Codebase patterns** (file:line evidence)
   - **Prior incidents** (specific intel/memory file referenced)
   - **Threat-model holes** (concrete failure scenario)
   - **Git-log lessons** (specific commit + lesson)
4. **Plan-quality table** — per task: ordering OK / dependency named / verify-gate concrete / reversibility classified / threat-modeled
5. **Suggested concrete edits** — exact text changes (current → proposed)

## Tone

Strict peer review. Zero-tolerance — if a single sentence's framing is less than perfectly defensible OR a single task's verify-gate is too vague, flag it. If absolutely nothing is left to flag, return `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` and let the loop terminate. Do NOT invent findings to seem thorough — the convergence event is real if and only if you genuinely have nothing to add.

End with the headline verdict on the LAST line of your response.
```

## Why each section matters

**"Fresh memory" framing.** The reviewer doesn't actually have memory between sessions — but explicitly stating this prevents the model from soft-anchoring on phrasing patterns it might recognize from training data. Reinforces independent fresh-eyes posture.

**Dual mandate (JOB 1 + JOB 2).** Without JOB 2, the reviewer becomes a pure plan critic and 80% of its capability is wasted. JOB 2 is what surfaces the patterns/incidents/threat-holes the planner missed by virtue of working from inside the planner's own context. The plan-flavored JOB 2 is materially different from the research-flavored JOB 2 — instead of "find papers in the literature," it's "find lessons in this specific codebase + project history."

**Concrete-evidence requirement on JOB 2.** Without "your JOB 2 yield comes from concrete codebase + intel + git-log evidence, NOT from speculation," the reviewer will hallucinate generic plan-improvement advice ("consider adding monitoring", "think about edge cases"). The convergence value comes from THIS project's specific patterns, not generic best practices.

**"Drafter priors" exemption.** Plans contain estimates and outcome distributions that are explicit testable hypotheses, not literature claims. Tell the reviewer to flag only unreasonable priors or unclear labeling, not the existence of priors.

**ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS sentinel.** The reviewer's output ends with this string when convergence is reached. The drafter scans the LAST line of the review file to detect convergence. Without a structured sentinel, parsing convergence is brittle.

**"Do NOT invent findings to seem thorough."** Frontier models have a tendency to over-deliver — without this clause, the reviewer may invent marginal complaints to look diligent. The convergence event has to be genuinely permitted to happen.

## What "good" JOB 2 yield looks like

The Phase 100 SPX vol research convergence loop's JOB 2 yield was 7 methodology-critical 2024-2026 papers Opus had missed (each surfaced via independent literature search). The plan flavor's JOB 2 yield should be analogously substantive — not "you should add error handling" but:

- "The plan's wave 2 step 3 (`migrate user_credentials table`) doesn't reference the prior migration at commit `f981cee` which added the same column to a different table and required a backfill — your step 3 will hit the same backfill issue. Reference: commit `f981cee`, memory file `migrations-backfill-pattern.md`."
- "The plan's threat model lists 'duplicate orders on candle roll' but doesn't reference the existing advisory lock at `backend/src/X.ts:142` (commit `4e23379`). Either the plan needs to declare 'use existing advisory lock' or it needs to explicitly reason about why the existing lock isn't sufficient."
- "Memory file `feedback-fill-model.md` says fill-model methodology errors flip KEEP↔PAUSE decisions on DOGE backtests by 4pp. Your plan's success criteria for the new strategy use the same fill-model pattern. Add a section addressing this."

These are concrete, verifiable, and immediately actionable. That's the bar.

## Build script template

Save the build/dispatch logic as a temp shell script — heredoc cat patterns inline GENESIS+CONTEXT+RESEARCH+PLAN cleanly.

See `scripts/dispatch_codex_review.sh` (and the per-flavor sibling scripts) in this skill for the canonical implementation.
