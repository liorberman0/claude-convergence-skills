# Claude convergence skills

Two sibling Claude Code skills that drive frontier-vs-frontier iterative convergence loops on high-stakes documents until both models agree with zero disagreements + no coverage gaps at any severity.

| Skill | Artifact under convergence | JOB 2 mandate |
|---|---|---|
| [`research-convergence-loop`](./research-convergence-loop/) | `RESEARCH.md` (research foundation, falsification spike priors, pre-registration docs) | Independent literature search — surface 2024-2026 academic + practitioner papers the drafter missed |
| [`plan-convergence-loop`](./plan-convergence-loop/) | `PLAN.md` (falsification spike plan, irreversible architectural plan, migration plan) | Surface what the planner missed — implementation patterns elsewhere in the codebase, prior incidents from `.planning/intel/` and memory feedback files, threat-model holes, git-log lessons |

## Shared discipline

Both skills enforce the same non-negotiable principles. The architecture is the same; the JOB 2 mandate differs.

- **Drafter verifies the reviewer.** Both models can be wrong. Reviewer claims are integrated only after independent verification against primary sources (academic papers / codebase / git log / intel files). Without this discipline the loop collapses to one-model + reviewer-approval.
- **Reviewer is also an independent investigator.** A frontier reviewer at xhigh has the capacity to surface things the drafter never knew. Wasting that on pure critique throws away ~80% of its value. Dual mandate (JOB 1 critique + JOB 2 surface what was missed) is enforced.
- **Anchoring-free rounds.** Each round is a fresh model instance with no memory. Prior reviews are NOT sent to the next round. The convergence claim is stronger if R(N+1) reaches zero independently.
- **Strict ZERO bar.** Convergence requires zero disagreements at any severity. Soft-converge (HIGH-only or zero-MED-and-below) is allowed by operator decision after the saturation signal — typically when JOB 2 yield drops to zero and remaining catches are documentation-precision only.
- **Audit trail.** Every round produces a `*-REVIEW-Rn.md` (the review) and `DEVIATIONS-FROM-REVIEW-Rn.md` (the integration record — verification method per catch, integrated vs pushed back, rationale). Convergence sign-off table inside the artifact records every round.

## Architecture

Both skills support **multi-CLI reviewer dispatch** (Codex+gpt-5.5 xhigh as the canonical convergence-tested default; Gemini, Claude separate session, OpenCode, local Ollama / LM Studio / llama.cpp also supported via flag-style invocation).

Both skills support **per-round agent isolation** for long convergence loops — Phase C (review dispatch + parse) and Phase D (Opus integration + DEVIATIONS write) can each run in their own isolated sub-agent so the orchestrator's main context stays clean across long loops.

See `references/multi-cli-dispatch.md` and `references/agent-isolation.md` in each skill for the patterns.

## Worked example

The `research-convergence-loop` skill was used end-to-end on a real research foundation document (SPX 0DTE volatility forecasting Phase 100, 2026-05-07/08). Trajectory across 11 rounds:

| Round | Catches | HIGH | New methodology-critical paper surfaced |
|---|---|---|---|
| R1 | 30 | 11 | — |
| R2 | 15 | 0 | — |
| R3 | 10 | 0 | Dew-Becker/Giglio (VRP alpha-decay) |
| R4 | 6 | 0 | Albers/Kestner (VIX1D overnight bias) |
| R5 | 3 | 0 | Cboe SPOTVOL/LTV decomposition |
| R6 | 4 | 0 | Papagelis/Dotsis (overnight-vs-intraday VRP) |
| R7 | 7 | 0 | Božović (SPXW 0DTE jump-premium) |
| R8 | 3 | **0** | Kurov/Halova Wolfe/Gilbert (disappearing pre-FOMC drift) |
| R9 | 5 | 0 | Beckmeyer/Branger/Gayda (direct SPX 0DTE retail-performance) |
| R10 | 4 | 0 | Adams/Dim/Eraker/Fontaine/Ornthanalai/Vilkov 2025 (0DTE volatility synthesis) |
| R11 | 4 | 0 | **None — JOB 2 saturation signal** |

7 methodology-critical papers integrated by GPT-5.5's independent literature search across the loop. 9 consecutive zero-HIGH rounds (R3-R11). Operator soft-converged at v12 after R11 returned zero coverage gaps + only citation-date hygiene catches.

## Installation

These skills are designed to be discovered by Claude Code at `~/.claude/skills/<skill-name>/SKILL.md`. To install:

```bash
# Option A: copy (snapshot)
cp -r research-convergence-loop ~/.claude/skills/
cp -r plan-convergence-loop ~/.claude/skills/

# Option B: symlink (so future repo edits flow through)
ln -s "$(pwd)/research-convergence-loop" ~/.claude/skills/research-convergence-loop
ln -s "$(pwd)/plan-convergence-loop" ~/.claude/skills/plan-convergence-loop
```

## Pre-flight requirements

- **Codex CLI ≥ v0.129** (`npm install -g @openai/codex`) — for `--codex` flavor (the convergence-tested default)
- **`codex login`** — uses the operator's ChatGPT subscription (`gpt-5.5` is currently only available via ChatGPT auth, not OpenAI API key)
- **`jq`** — for the local-model dispatchers (Ollama / LM Studio / llama.cpp); install via `brew install jq` on macOS
- **Optional**: `gemini`, `claude`, `opencode` CLIs for the corresponding reviewer flavors

The `--codex` flavor includes a workaround for the broken `codex-companion` shim (v1.0.4 as of May 2026) that prevents `gpt-5.5` from working through `Skill(skill="codex:rescue")` or `Agent(subagent_type="codex:codex-rescue")`. The workaround calls the standalone `codex` binary directly. See `research-convergence-loop/references/codex-bypass.md` for the full pitfall analysis.

## When to use which

- **Research foundation document, falsification spike priors, pre-registration:** `research-convergence-loop`
- **Falsification spike plan, irreversible architectural plan, migration plan, plan gating weeks of downstream work:** `plan-convergence-loop`
- **Routine implementation plan where HIGH-only is fine:** use the existing `gsd-plan-review-convergence` skill (HIGH-only, 3-cycle cap) instead. `plan-convergence-loop` is deliberately stricter and slower; the right mental model is "use this when a missed methodology gap would cost weeks."
- **Quick fact-check or one-off code review:** neither — use `WebFetch` or `gsd-review` directly.

## Status

Both skills are first-shipped 2026-05-08. The `research-convergence-loop` is convergence-tested via the SPX vol Phase 100 worked example above. The `plan-convergence-loop` is shipped but not yet run on a real PLAN.md — the natural validation is to use it on the next high-stakes plan that comes through.

## License

MIT (see [LICENSE](./LICENSE)).
