---
name: plan-convergence-loop
description: "Run a frontier-vs-frontier (Claude Opus ↔ Codex GPT-5.5 xhigh / Gemini / etc.) iterative plan convergence loop on a PLAN.md (or any plan-class document) until both models agree with zero disagreements + no coverage gaps at any severity. Use this skill when the user wants a PLAN.md / falsification spike plan / irreversible architectural plan / migration plan rigorously verified by two independent frontier models — including any of: 'I want both models to agree on the plan', 'run a plan convergence loop', 'find gaps the planner missed', 'check this plan for missed implementation patterns or prior-incident lessons', 'don't anchor on the planner — get an independent pass', or any plan where one missed methodology gap would cost weeks of wrong-conclusion work. Sibling skill to `research-convergence-loop` (which does the same thing for RESEARCH.md). Differs from the GSD-built-in `gsd-plan-review-convergence` skill in three ways: stricter bar (zero-at-any-severity vs HIGH-only), drafter-verifies-reviewer discipline (don't rubber-stamp), and reviewer dual-mandate (JOB 1 critique + JOB 2 surface what the planner missed: implementation patterns from elsewhere in the codebase, prior-incident lessons from intel/memory/git-log, threat-model holes). For routine implementation plans the GSD HIGH-only 3-cycle loop is right-sized; this skill is for falsification spikes, irreversible architectural plans, or any plan where one missed methodology gap costs weeks."
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - WebFetch
  - WebSearch
  - AskUserQuestion
  - Agent
---

# Plan convergence loop

## What this skill does

Drive an iterative plan convergence loop where Claude (Opus) drafts a `PLAN.md`, a frontier reviewer (Codex+gpt-5.5 xhigh by default; switchable via `--gemini`, `--claude`, etc.) critiques it AND independently surfaces what the planner missed, then Opus verifies each catch against primary sources (codebase grep, git log, .planning/intel files, memory feedback docs) before integrating. The loop continues until the reviewer returns `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS`.

The output is a plan document where every step, ordering choice, and threat-model assumption is signed off by two frontier models, with a complete audit trail of every disagreement, every verification, and every accepted/rejected change.

## When this skill is the right tool

Use it when the user wants:
- A high-stakes plan rigorously verified — falsification spike plans, irreversible architectural plans, migration plans, plans gating weeks of downstream work
- Independent search beyond what the planner already knew — patterns from elsewhere in the codebase, prior-incident lessons, threat-model holes
- An audit trail of how the plan evolved across rounds

Do NOT use it for:
- Routine implementation plans (`gsd-plan-review-convergence` is right-sized — HIGH-only, 3-cycle cap)
- Plans where small ordering tweaks are reversible during execution
- Quick task lists / todo planning

This skill is deliberately strict and slow. The right mental model: "use this when a missed methodology gap would cost you weeks."

## Core principles (the WHY)

These are non-negotiable. They make the loop produce signal instead of noise.

**Both models can be wrong, so the drafter verifies the reviewer.** When the reviewer says "your migration plan misses the V2 SDK swap step," the drafter does NOT just integrate. They `grep` the codebase, read `.planning/intel/`, check git log, and confirm the gap actually exists before integrating. Reviewer claims become integrated only after independent verification. Memory: `feedback-cross-ai-convergence-verify-reviewer.md`.

The whole reason for the two-model loop is that EITHER side can be wrong. If the drafter rubber-stamps the reviewer, the loop collapses to a one-model pass with extra steps — the second-model insurance disappears.

**The reviewer is also an independent investigator, not just a critic.** A frontier reviewer at xhigh has the capacity to surface implementation patterns from elsewhere in the codebase that the planner didn't notice, prior-incident lessons from `.planning/intel/` or memory feedback files that the planner didn't consult, and threat-model holes the planner didn't enumerate. Wasting that on pure plan critique throws away ~80% of its value. The dispatch prompt mandates BOTH JOBS:

- **JOB 1 — Critique the plan as written.** Are tasks ordered correctly? Are dependencies named? Are blocking constraints handled? Are reversible/irreversible steps clearly marked? Does each step have a clear verify gate?
- **JOB 2 — Surface what the planner missed.** Search the codebase, the .planning/ intel, memory feedback files, and git log for: (a) similar implementations elsewhere this plan should mirror, (b) prior incidents this plan ignores, (c) threat-model holes the planner didn't enumerate. Bring NEW critique angles, not just re-litigate what's already in the plan.

JOB 2 yield for a plan looks like: "you cite the V2 migration intel doc but the plan doesn't address X failure mode that intel section §3 explicitly flags," or "the codebase has a pattern at `backend/src/Y/Z.ts` that does this same operation idempotently — your plan's step 4 doesn't replicate that idempotency and will produce duplicate writes under retry."

**Each round is a fresh model instance with no memory.** The reviewer starts each round with zero recollection of what prior rounds caught. Only what's in the dispatch prompt matters. This is a feature, not a bug — it's how independent fresh-eyes review actually works. The drafter does NOT send prior reviews or DEVIATIONS docs to the next round. Anchoring-free dispatch is the cleaner default.

If a fresh reviewer in round N+2 still surfaces something round N already raised, that means the drafter didn't actually fix it — useful signal. If fresh reviewer finds something genuinely new, that's the JOB 2 yield.

**Track the convergence trajectory, not just the latest verdict.** Catches per round and HIGH severity per round are the discriminating signals. A healthy trajectory shrinks total catches and drops HIGH severity to zero by R2-R3. See `references/convergence-metrics.md` for healthy and unhealthy patterns.

**Strict ZERO bar — no soft-converge by default.** Unlike `gsd-plan-review-convergence` (HIGH-only, 3-cycle cap), this skill targets zero disagreements at any severity. The reason: in a falsification-spike-class plan, a LOW-severity catch like "your sentinel-day list misses Aug 5 2024 yen-carry unwind" can flip the spike's verdict from STOP to GO. Documentation precision matters at this severity tier. For routine plans where LOW-severity catches genuinely don't matter, use `gsd-plan-review-convergence` instead.

## Reviewer flavors and pre-flight setup

Default reviewer is **Codex + gpt-5.5 xhigh** (`--codex` flag) — same convergence-tested pairing as the sibling research-convergence-loop. Other reviewers are supported via flag-style invocation; see `references/multi-cli-dispatch.md` for the full tradeoff matrix.

| Flag | Reviewer | Pre-flight check |
|---|---|---|
| `--codex` (default) | Codex + gpt-5.5 xhigh | `codex --version` ≥ 0.129; `codex login` |
| `--gemini` | Gemini CLI | `command -v gemini` |
| `--claude` | Claude (separate session) | `command -v claude` |
| `--opencode` | OpenCode | `command -v opencode` |
| `--ollama` | Local Ollama | `curl $OLLAMA_HOST/api/tags`; defaults `http://localhost:11434` |
| `--lm-studio` | Local LM Studio | `curl $LM_STUDIO_HOST/v1/models`; defaults `http://localhost:1234` |
| `--llama-cpp` | Local llama.cpp | `curl $LLAMA_CPP_HOST/health`; defaults `http://localhost:8080` |
| `--all` | Every available reviewer in parallel | Each pre-flight individually; integration cost scales linearly |

For the `--codex` default specifically, see `references/codex-bypass.md` — the standalone Codex CLI v0.129+ supports gpt-5.5 directly; the `codex-companion` shim (v1.0.4 as of May 2026) does NOT, so we bypass it.

## File structure (one canonical layout)

```
{plan_root}/
├── PLAN.md                          # single canonical file; header tracks Round N
├── PLAN-REVIEW-R1.md                # reviewer's review of v1
├── PLAN-REVIEW-R2.md                # reviewer's review of v2 (etc., one per round)
├── DEVIATIONS-FROM-REVIEW-R1.md     # Opus response: what was integrated, what was pushed back
├── DEVIATIONS-FROM-REVIEW-R2.md
└── (optional) GENESIS.md, CONTEXT.md  # included in dispatch every round

If part of a GSD phase (typical case):
.planning/phases/{phase}-{name}/
├── {phase}-CONTEXT.md               # WHAT the phase delivers (operator vocab translated)
├── {phase}-RESEARCH.md              # locked research foundation (from research-convergence-loop)
├── {phase}-PLAN.md                  # the plan under convergence
├── {phase}-PLAN-REVIEW-R1.md
├── {phase}-DEVIATIONS-FROM-REVIEW-R1.md
└── ...
```

The single canonical `PLAN.md` gets progressively updated; the round number lives in its YAML/header field, NOT in the filename. Each round's review and deviations docs live alongside it as the audit trail.

## The loop (high-level)

```
Phase A — Setup            (one-time per project)
Phase B — Round 0          Opus drafts PLAN.md v1 from CONTEXT + RESEARCH (typically using gsd-plan-phase or equivalent)
Phase C — Round N (odd)    Reviewer critiques current draft + surfaces what planner missed
Phase D — Round N+1 (even) Opus integrates with verification, drafts next version
                            ↓
                     If REVISE_NEEDED → loop back to Phase C
                     If ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS → CONVERGED
```

### Phase A — Setup

1. **Establish the plan root.** Create `{plan_root}/PLAN.md` if from scratch. If a draft already exists (typically from `gsd-plan-phase` execution), use that as v1.

2. **(Recommended) Create or surface GENESIS + CONTEXT.** GENESIS captures *why the project exists* (origin, operator philosophy, quality bar). CONTEXT captures *what the phase delivers* (scope, success criteria, decision boundaries). Both get inlined into every round's dispatch prompt so the reviewer understands what the plan is gating.

3. **Confirm the convergence bar with the operator** via `AskUserQuestion`:
   - Zero HIGH disagreements (use `gsd-plan-review-convergence` instead — it does this faster)
   - Zero disagreements at any severity (this skill's default; appropriate for falsification spikes / irreversible architectural plans)

4. **Confirm verification discipline.** Always: "drafter verifies every reviewer claim before integrating — codebase grep, .planning/intel reads, git log, memory feedback file checks." Operator-locked.

5. **Confirm independent dispatch mode.** Always: only GENESIS + CONTEXT + RESEARCH + PLAN.md sent to each round. No prior reviews, no DEVIATIONS docs. Anchoring-free.

### Phase B — Round 0 (Opus drafts v1)

Write the initial PLAN.md (or use the output of `gsd-plan-phase`). The header should include:

```markdown
**Round:** 0 (Opus initial draft)
**Date:** YYYY-MM-DD
**Inputs consumed:** {phase}-CONTEXT.md, {phase}-RESEARCH.md, .planning/intel/ files X/Y/Z, memory feedback files A/B
**Convergence bar:** [zero HIGH | zero ANY]
```

Standard sections to include in the body:
- §0 What this plan is and is not
- §1 Goal + acceptance criteria + verify-gates
- §2 Wave/task breakdown with explicit dependencies
- §3 Threat model + reversibility classification per task
- §4 Anti-bug checklist (hard-learned from prior incidents)
- §5 Sentinel cases / red-team scenarios
- §convergence sign-off table (gets a row added per round)

Anti-patterns to avoid in Round 0 (R1 will catch these and force rework):
- Tasks ordered without explicit dependency rationale
- Reversibility class missing per task
- Verify-gates implicit ("we'll know when it works") rather than concrete
- No anti-bug checklist when prior incidents in `.planning/intel/` are directly relevant
- Threat model that only covers happy-path failures

### Phase C — Round N (reviewer dispatch)

For each odd N (1, 3, 5, ...), dispatch a fresh review.

**Use the per-flavor dispatch script.** Each reviewer has its own runnable dispatcher in `scripts/`, all sharing the same 5-positional-arg shape:

```bash
PID=$(/path/to/scripts/dispatch_<flavor>_review.sh \
  $ROUND_N \
  /path/to/PLAN.md \
  /path/to/GENESIS.md \
  /path/to/CONTEXT.md \
  /path/to/PLAN-REVIEW-Rn.md)
```

Available flavors (see `references/multi-cli-dispatch.md` for the tradeoff matrix):

- `dispatch_codex_review.sh` — Codex + gpt-5.5 xhigh (canonical, bypass-aware per `references/codex-bypass.md`)
- `dispatch_gemini_review.sh` — Gemini CLI
- `dispatch_claude_review.sh` — Claude separate session
- `dispatch_opencode_review.sh` — OpenCode wrapper
- `dispatch_ollama_review.sh` — local Ollama OpenAI-compatible
- `dispatch_lm_studio_review.sh` — local LM Studio OpenAI-compatible
- `dispatch_llama_cpp_review.sh` — local llama.cpp OpenAI-compatible

In a separate `Bash run_in_background` call, poll for completion:

```bash
until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
```

When the process exits, parse `/tmp/<flavor>-r${ROUND_N}-raw-output.txt` into the final `PLAN-REVIEW-Rn.md`.

The full Round-N plan-review prompt template (with explanation of why each section matters) is in `references/prompt-templates.md`.

#### Optional: per-round agent isolation

For long convergence loops (4+ rounds expected), Phase C and Phase D can each run in their own isolated sub-agent so the orchestrator's main context stays clean. This is the right call when the artifact is going to be load-bearing for downstream work and you expect a long loop. For short ad-hoc loops (1-3 rounds), inline orchestration is simpler and faster. See `references/agent-isolation.md` for the spawn pattern, what to isolate, and when to skip.

### Phase D — Round N+1 (Opus integrates with verification)

For each even N+1 (2, 4, 6, ...), Opus reads the review and integrates with **independent verification** of every catch.

**D1 — Verify each catch against codebase + intel.** Walk the review's disagreements + augmentations. For each:

- **Objective claim about the codebase** ("file X has pattern Y", "function Z is called from line N of file M"): grep / Read the actual file. Confirm or refute the reviewer's claim before integrating.
- **Objective claim about prior incidents** ("memory feedback file X says Y", ".planning/intel/ describes Z"): Read the actual file. Confirm or refute.
- **Objective claim about git log** ("the last migration of this kind happened in commit X"): `git log --oneline --grep=...` or read the commit. Confirm or refute.
- **Judgment call** (task ordering, threat-model emphasis, framing): form your own view. If you disagree with the reviewer after consideration, push back rather than capitulate.
- **Self-evident error** (internal inconsistency, broken cross-ref): grep + fix.

Do NOT rubber-stamp. The convergence target is two-model agreement on plan correctness, not one-model + reviewer-approval.

**D2 — Apply edits to PLAN.md.** Use `Edit` (preferred — targeted changes) or `Write` (only for full rewrites). Update header `Round: N+1`. Update the threat-model / anti-bug checklist / sentinel-cases sections as new content is introduced. Add a row to the convergence sign-off table. Update the footer.

**D3 — Write `DEVIATIONS-FROM-REVIEW-Rn.md`.** Document for each catch:
- Verification method used (grep result, file read, git log query)
- Outcome (integrated as-is / reframed / pushed back)
- Rationale if pushed back

Track convergence trajectory: catches per round, HIGH severity per round, JOB 2 yield (new patterns / incidents / threat-model holes surfaced).

**D4 — Decide whether to dispatch Round N+2.**
- If reviewer returned `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` AND the drafter agrees on independent verification → **CONVERGED**. Lock PLAN.md, move to next workflow (typically `/gsd-execute-phase`).
- If `REVISE_NEEDED` → dispatch the next round.
- If catches stop shrinking across 2-3 rounds → escalate to operator. May indicate genuine impasse vs reviewer fixation. See `references/convergence-metrics.md` for unhealthy-pattern handling.

## Reference materials

- `references/codex-bypass.md` — broken codex-companion shim explanation, bypass pattern, output cleanup
- `references/prompt-templates.md` — Round-N plan-review prompt template (PLAN-flavored JOB 2)
- `references/convergence-metrics.md` — what to track per round, healthy vs unhealthy patterns, soft-convergence rules
- `references/agent-isolation.md` — per-round agent isolation for long loops
- `references/multi-cli-dispatch.md` — reviewer-flavor tradeoff matrix and recommended pairings

## Bundled scripts

All per-flavor dispatchers share the same 5-positional-arg shape: `<round_n> <plan_md> <genesis_md> <context_md> <output_review_md>`. Each does pre-flight, builds prompt with inlined GENESIS+CONTEXT+PLAN, fires its CLI in the background, disowns, and echoes PID.

- `scripts/dispatch_codex_review.sh` — Codex + gpt-5.5 xhigh (default, bypass-aware)
- `scripts/dispatch_gemini_review.sh` — Gemini CLI
- `scripts/dispatch_claude_review.sh` — Claude separate session (`claude -p`)
- `scripts/dispatch_opencode_review.sh` — OpenCode wrapper (`opencode run`)
- `scripts/dispatch_ollama_review.sh` — Ollama OpenAI-compatible (env: `OLLAMA_HOST`, `OLLAMA_MODEL`)
- `scripts/dispatch_lm_studio_review.sh` — LM Studio OpenAI-compatible (env: `LM_STUDIO_HOST`, `LM_STUDIO_MODEL`)
- `scripts/dispatch_llama_cpp_review.sh` — llama-server OpenAI-compatible (env: `LLAMA_CPP_HOST`, `LLAMA_CPP_MODEL`)

## Relationship to other GSD skills

This skill **does NOT replace** `gsd-plan-phase` — that skill creates the initial PLAN.md draft. Use `gsd-plan-phase` first; then if the plan gates high-stakes work, run this convergence loop on top of its output.

This skill **does NOT replace** `gsd-plan-review-convergence` — that skill is HIGH-only with a 3-cycle cap and is right-sized for routine implementation plans. This skill is for the rare plans where strict convergence pays off (falsification spikes, irreversible architectural plans, migration plans gating weeks of downstream work).

**Sibling skill:** `research-convergence-loop` runs the same convergence pattern on a RESEARCH.md (research foundation document) instead of a PLAN.md. The discipline is identical; the JOB 2 mandate differs (research-loop = literature search; plan-loop = codebase patterns + prior incidents + threat-model holes).

## What "done" looks like

A locked `PLAN.md` v(N) where:
- Reviewer returned `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` on round N-1
- Opus independently verified the no-disagreement verdict (spot-check that the plan does indeed handle known major risks for the phase type)
- The convergence sign-off table inside PLAN.md records the round at which both models reached zero
- The full audit trail (all `PLAN-REVIEW-Rn.md` + `DEVIATIONS-FROM-REVIEW-Rn.md`) is committed to the repository

This plan becomes ready for `/gsd-execute-phase` execution. Don't skip the convergence — executing on top of an unverified plan is what this loop exists to prevent.
