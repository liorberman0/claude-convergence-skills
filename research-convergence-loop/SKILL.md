---
name: research-convergence-loop
description: "Run a frontier-vs-frontier (Claude Opus 4.7 ↔ Codex GPT-5.5 xhigh) iterative research convergence loop on a foundation document until both models agree on every claim with zero disagreements + no coverage gaps. Use this skill whenever the user wants a RESEARCH.md / research foundation / pre-registration document that is rigorously verified by two independent frontier models — including any of: 'I want both models to agree on the research', 'run a convergence loop', 'make sure citations are verified against primary sources', 'don't anchor on one agent — get an independent pass', 'build the perfect system; if there's no edge, find it because the methodology is solid', or any project where a SINGLE-agent research pass would risk citation fabrications, over-read abstracts, or missed 2024-2026 literature. Bypasses the broken codex-companion shim by calling the standalone codex CLI directly with gpt-5.5 + xhigh reasoning. Originated 2026-05-07/08 SPX vol Phase 100; achieved 30→15→10→6→3→4 catch trajectory across 6 rounds with zero HIGH severity from R2 onward and 4 substantive methodology-critical findings introduced by GPT-5.5's independent research mandate."
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - WebFetch
  - WebSearch
  - AskUserQuestion
---

# Research convergence loop

## What this skill does

Drive an iterative research convergence loop where Claude (Opus) drafts a `RESEARCH.md`, Codex (GPT-5.5 xhigh) reviews it AND does independent literature research, then Opus verifies each catch against primary sources before integrating. The loop continues until GPT-5.5 returns `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS`.

The output is a research foundation document where every claim is signed off by two frontier models, with a complete audit trail of every disagreement, every verification, and every accepted/rejected change.

## When this skill is the right tool

Use it when the user wants:
- A research foundation document (`RESEARCH.md`) for a falsification spike, plan, or strategy decision
- Citations rigorously verified against primary sources, not just plausibly cited
- Genuine literature search beyond what the drafter already knew
- An audit trail of how the document evolved across rounds

Do NOT use it for:
- Quick fact-checks (single `WebFetch` is enough)
- Code review (`gsd-review`, `gsd-code-review`)
- Plan convergence (`gsd-plan-review-convergence` is the GSD-aware analog for `PLAN.md`)
- Throwaway research questions

## Core principles (the WHY)

These are non-negotiable. They make the loop produce signal instead of noise.

**Both models can be wrong, so the drafter verifies the reviewer.** When GPT-5.5 says "your NBER ID is wrong, the correct one is w20047," the drafter does NOT just integrate. They `WebFetch` the NBER URL and confirm the actual title. Reviewer claims become integrated only after independent primary-source verification. Memory: `feedback-cross-ai-convergence-verify-reviewer.md`.

The whole reason for the two-model loop is that EITHER side can be wrong. If the drafter rubber-stamps the reviewer, the loop collapses to a one-model pass with extra steps — the second-model insurance disappears.

**The reviewer is also an independent researcher, not just a fact-checker.** GPT-5.5 xhigh has the capacity to surface 2024-2026 literature the drafter never knew existed. Wasting that on pure citation auditing throws away ~80% of its value. The dispatch prompt mandates BOTH JOBS: (1) verify existing claims, (2) independently search for what was missed. Memory: `feedback-cross-ai-reviewer-also-researcher.md`.

In the originating SPX vol session, JOB 2 surfaced four methodology-critical papers Opus had missed: Dew-Becker/Giglio (VRP decline), Albers/Kestner (VIX1D overnight bias), Cboe SPOTVOL/LTV decomposition, and Papagelis/Dotsis (overnight-vs-intraday VRP decomposition). Each materially shaped the downstream Phase 1 plan.

**Each round is a fresh model instance with no memory.** GPT-5.5 starts each round with zero recollection of what prior rounds caught. Only what's in the dispatch prompt matters. This is a feature, not a bug — it's how independent fresh-eyes review actually works. The drafter does NOT send prior reviews or DEVIATIONS docs to the next round. Anchoring-free dispatch is the cleaner default.

If a fresh GPT-5.5 in round N+2 still surfaces something round N already raised, that means the drafter didn't actually fix it — useful signal. If fresh GPT-5.5 finds something genuinely new, that's the JOB 2 yield.

**Track the convergence trajectory, not just the latest verdict.** Catches per round and HIGH severity per round are the discriminating signals. A healthy trajectory shrinks total catches and drops HIGH severity to zero by R2-R3. See `references/convergence-metrics.md` for healthy and unhealthy patterns and what to do about each.

## Reviewer flavors and pre-flight setup

Default reviewer is **Codex + gpt-5.5 xhigh** (`--codex` flag) — the convergence-tested pairing for the Phase 100 SPX vol example. Other reviewers are supported via flag-style invocation; see `references/multi-cli-dispatch.md` for the full tradeoff matrix.

| Flag | Reviewer | Pre-flight check |
|---|---|---|
| `--codex` (default) | Codex + gpt-5.5 xhigh | `codex --version` ≥ 0.129; `codex login` (uses ChatGPT subscription, not OpenAI API key) |
| `--gemini` | Gemini CLI | `command -v gemini` |
| `--claude` | Claude (separate session) | `command -v claude` |
| `--opencode` | OpenCode | `command -v opencode` |
| `--ollama` | Local Ollama | `curl $OLLAMA_HOST/api/tags`; defaults `http://localhost:11434`, model `llama3.1:70b` |
| `--lm-studio` | Local LM Studio | `curl $LM_STUDIO_HOST/v1/models`; defaults `http://localhost:1234` |
| `--llama-cpp` | Local llama.cpp server | `curl $LLAMA_CPP_HOST/health`; defaults `http://localhost:8080` |
| `--all` | Every available reviewer in parallel | Each pre-flight individually; cost+integration-time scales linearly |

For the `--codex` default specifically:

1. **Verify Codex CLI ≥ v0.129.** Run `codex --version`. If older, `npm install -g @openai/codex`. The standalone CLI supports `gpt-5.5`; the codex-companion shim (v1.0.4 as of May 2026) does NOT. See `references/codex-bypass.md` for the full pitfall analysis.

2. **Confirm `gpt-5.5` model is in the picker.** Run `codex exec -c sandbox_mode='read-only' "list available models"`. Should show `gpt-5.5` with reasoning levels `low / medium / high / xhigh`. If `gpt-5.5` is missing, the local CLI is too old.

3. **Confirm Codex auth.** ChatGPT login via `codex login` if not already authenticated. The auth uses the user's ChatGPT subscription, not an OpenAI API key — `gpt-5.5` is currently only available via ChatGPT auth.

## File structure (one canonical layout)

```
{research_root}/
├── RESEARCH.md                          # single canonical file; header tracks Round N
├── RESEARCH-REVIEW-R1.md                # GPT-5.5 review of v1
├── RESEARCH-REVIEW-R2.md                # GPT-5.5 review of v2 (etc., one per round)
├── DEVIATIONS-FROM-REVIEW-R1.md         # Opus response: what was integrated, what was pushed back
├── DEVIATIONS-FROM-REVIEW-R2.md
└── (optional) GENESIS.md, CONTEXT.md    # included in dispatch every round

If part of a GSD phase:
.planning/phases/{phase}-{name}/
├── {phase}-GENESIS.md                   # WHY the project exists / operator philosophy
├── {phase}-CONTEXT.md                   # WHAT the doc is for / scope / discipline
├── {phase}-RESEARCH.md                  # symlink to research_root/RESEARCH.md
└── {phase}-PLAN.md                      # written AFTER convergence
```

The single canonical `RESEARCH.md` gets progressively updated; the round number lives in its YAML/header field, NOT in the filename. Each round's review and deviations docs live alongside it as the audit trail.

## The loop (high-level)

```
Phase A — Setup            (one-time per project)
Phase B — Round 0          Opus drafts RESEARCH.md v1 from prior context
Phase C — Round N (odd)    GPT-5.5 reviews current draft
Phase D — Round N+1 (even) Opus integrates with verification, drafts next version
                            ↓
                     If REVISE_NEEDED → loop back to Phase C
                     If ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS → CONVERGED
```

### Phase A — Setup

1. **Establish the research root.** Create `{research_root}/RESEARCH.md` if from scratch. If prior work exists (SURVEY.md from an agent pass, draft research docs), list them as predecessor inputs in v1's header.

2. **(Recommended) Create GENESIS + CONTEXT.** GENESIS captures *why the project exists* (origin, operator philosophy, quality bar). CONTEXT captures *what the document is for* (scope, methodology discipline, decision boundaries). Both get inlined into every round's dispatch prompt so GPT-5.5 understands this is a research foundation — not a publishable paper.

3. **Confirm the convergence bar with the operator** via `AskUserQuestion`:
   - Zero HIGH disagreements (recommended for most projects)
   - Zero disagreements at any severity (strictest; SPX vol example used this)

4. **Confirm citation discipline.** Always: "GPT-5.5 verifies citations against primary sources every round." Operator-locked.

5. **Confirm independent dispatch mode.** Always: only GENESIS + CONTEXT + RESEARCH.md sent to each round. No prior reviews, no DEVIATIONS docs. Anchoring-free.

### Phase B — Round 0 (Opus drafts v1)

Write the initial RESEARCH.md. The header should include:

```markdown
**Round:** 0 (Opus 4.7 initial draft)
**Date:** YYYY-MM-DD
**Predecessor inputs:** [list any prior surveys / agent passes]
**Convergence bar:** [zero HIGH | zero ANY]
```

Standard sections to include in the body:
- §0 What this document is and is not
- §1-N topic-specific structure / mechanism / data / evidence
- §honest verdict / assessment
- §verified-citation table (every cited source with status)
- §convergence sign-off table (gets a row added per round)

Anti-patterns to avoid in Round 0 (R1 will catch these and force rework):
- Citations made without primary-source verification
- Quantitative claims without sourcing (relabel as "Opus priors" if intentional, or drop)
- Rhetorical compression of mixed evidence into stronger consensus claim than the literature supports

### Phase C — Round N (reviewer dispatch)

For each odd N (1, 3, 5, ...), dispatch a fresh review.

**Use the per-flavor dispatch script.** Each reviewer has its own runnable dispatcher in `scripts/`, all sharing the same 5-positional-arg shape:

```bash
PID=$(/path/to/scripts/dispatch_<flavor>_review.sh \
  $ROUND_N \
  /path/to/RESEARCH.md \
  /path/to/GENESIS.md \
  /path/to/CONTEXT.md \
  /path/to/RESEARCH-REVIEW-Rn.md)
```

Available flavors (pick based on the matrix in `references/multi-cli-dispatch.md`):

- `dispatch_codex_review.sh` — Codex + gpt-5.5 xhigh (canonical, convergence-tested, bypasses the companion shim per `references/codex-bypass.md`)
- `dispatch_gemini_review.sh` — Gemini CLI (cross-vendor adversarial second opinion)
- `dispatch_claude_review.sh` — Claude separate session (independence-from-self check; weaker than cross-vendor)
- `dispatch_opencode_review.sh` — OpenCode wrapper
- `dispatch_ollama_review.sh` — local Ollama OpenAI-compatible endpoint
- `dispatch_lm_studio_review.sh` — local LM Studio OpenAI-compatible endpoint
- `dispatch_llama_cpp_review.sh` — local llama.cpp server OpenAI-compatible endpoint

Each dispatcher builds the prompt with GENESIS + CONTEXT + RESEARCH inlined, fires its CLI in the background, disowns the process, and returns the PID on stdout.

In a separate `Bash run_in_background` call, poll for completion:

```bash
until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
```

When the process exits, parse `/tmp/<flavor>-r${ROUND_N}-raw-output.txt` into the final `RESEARCH-REVIEW-Rn.md`. Cleanup pattern is flavor-specific (Codex has session-header + tokens-used footer; Gemini differs; local models have minimal cruft) — the canonical Codex pattern is in `references/codex-bypass.md`.

The full Round-N review prompt template (with explanation of why each section matters) is in `references/prompt-templates.md`. Each per-flavor dispatcher inlines a flavor-tuned variant of that template.

#### Optional: per-round agent isolation

For long convergence loops (4+ rounds expected), Phase C and Phase D can each run in their own isolated sub-agent so the orchestrator's main context stays clean. This is the right call when the artifact is going to be load-bearing for downstream work and you expect a long loop. For short ad-hoc loops (1-3 rounds), inline orchestration is simpler and faster. See `references/agent-isolation.md` for the spawn pattern, what to isolate, and when to skip.

### Phase D — Round N+1 (Opus integrates with verification)

For each even N+1 (2, 4, 6, ...), Opus reads the review and integrates with **independent verification** of every catch.

**D1 — Verify each catch.** Walk the review's disagreements + augmentations. For each:
- **Objective claim** (paper ID, date, abstract content, definition, DOI): WebFetch / WebSearch the primary source. Confirm or refute the reviewer's claim before integrating.
- **Judgment call** (rhetorical phrasing, ranking, framing): form your own view. If you disagree with the reviewer after consideration, push back rather than capitulate.
- **Self-evident error** (internal inconsistency, stale text, broken link): grep + fix.

Do NOT rubber-stamp. The convergence target is two-model agreement on truth, not one-model + reviewer-approval.

**D2 — Apply edits to RESEARCH.md.** Use `Edit` (preferred — targeted changes) or `Write` (only for full rewrites). Update header `Round: N+1`. Update the verified-citation table with any status changes. Add a row to the convergence sign-off table. Update the footer.

**D3 — Write `DEVIATIONS-FROM-REVIEW-Rn.md`.** Document for each catch:
- Verification method used
- Outcome (integrated as-is / reframed / pushed back)
- Rationale if pushed back

Track convergence trajectory: catches per round, HIGH severity per round.

**D4 — Decide whether to dispatch Round N+2.**
- If GPT-5.5 returned `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` AND the drafter agrees on independent verification → **CONVERGED**. Lock RESEARCH.md, move to next workflow.
- If `REVISE_NEEDED` → dispatch the next round.
- If catches stop shrinking across 2-3 rounds → escalate to operator. May indicate genuine impasse vs reviewer fixation. See `references/convergence-metrics.md` for unhealthy-pattern handling.

## Reference materials

- `references/codex-bypass.md` — full explanation of the broken codex-companion shim, the bypass pattern, output cleanup, and pre-flight checks
- `references/prompt-templates.md` — the canonical Round-N review prompt with explanation of why each section matters
- `references/convergence-metrics.md` — what to track each round, healthy vs unhealthy trajectory patterns, when to declare soft convergence
- `references/agent-isolation.md` — per-round agent isolation pattern for long loops (Phase C + Phase D each in their own sub-agent), what to isolate, when to skip
- `references/multi-cli-dispatch.md` — reviewer-flavor tradeoff matrix (Codex / Gemini / Claude / OpenCode / Ollama / LM Studio / llama.cpp / `--all`), recommended pairings, when each makes sense

## Bundled scripts

All per-flavor dispatchers share the same 5-positional-arg shape: `<round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>`. Each does pre-flight, builds prompt with inlined GENESIS+CONTEXT+ARTIFACT, fires its CLI in the background, disowns, and echoes PID.

- `scripts/dispatch_codex_review.sh` — Codex + gpt-5.5 xhigh (default, bypass-aware)
- `scripts/dispatch_gemini_review.sh` — Gemini CLI
- `scripts/dispatch_claude_review.sh` — Claude separate session (`claude -p`)
- `scripts/dispatch_opencode_review.sh` — OpenCode wrapper (`opencode run`)
- `scripts/dispatch_ollama_review.sh` — Ollama OpenAI-compatible endpoint (env: `OLLAMA_HOST`, `OLLAMA_MODEL`)
- `scripts/dispatch_lm_studio_review.sh` — LM Studio OpenAI-compatible endpoint (env: `LM_STUDIO_HOST`, `LM_STUDIO_MODEL`)
- `scripts/dispatch_llama_cpp_review.sh` — llama-server OpenAI-compatible endpoint (env: `LLAMA_CPP_HOST`, `LLAMA_CPP_MODEL`)

## Live example

`/Users/liorberman/Developer/polymarket-bot/research/spx-vol-research/` is the originating live example:
- `RESEARCH.md` (final converged document — example of the structure to aim for)
- `RESEARCH-REVIEW-R1.md` through `RESEARCH-REVIEW-R6.md` (example of how reviews evolve across rounds)
- `DEVIATIONS-FROM-REVIEW-R1.md` through `R6.md` (example of integration discipline + how pushbacks get documented)

Trajectory across the example: 30 → 15 → 10 → 6 → 3 → 4 catches. Six rounds, four methodology-critical findings introduced by GPT-5.5's independent research mandate, zero HIGH severity from R2 onward.

## What "done" looks like

A locked `RESEARCH.md` v(N) where:
- GPT-5.5 returned `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` on round N-1
- Opus independently verified the no-disagreement verdict (spot-check that the document does indeed address known major findings in the field)
- The convergence sign-off table inside RESEARCH.md records the round at which both models reached zero
- The full audit trail (all `RESEARCH-REVIEW-Rn.md` + `DEVIATIONS-FROM-REVIEW-Rn.md`) is committed to the repository

This document becomes the foundation for the next workflow (PLAN.md / strategy / decision artifact). Don't skip the convergence — locking on top of unverified research is what the loop exists to prevent.
