# Per-round agent isolation

## Why isolate

The convergence loop was originally built to run inline in the orchestrator's main context. That works for short loops (~3-5 rounds) but degrades for long ones for two reasons:

- **Context bloat.** Each round's review file is 3-15KB; each integration cycle reads dozens of lines of the artifact under convergence; primary-source verification adds WebFetch/WebSearch results. By round 8-10 the orchestrator is carrying tens of KB of per-round detail it doesn't actually need anymore — only the round-by-round summary matters once a round is integrated.
- **Failure radius.** A single round's integration that goes sideways (bad WebFetch, misread reviewer claim, partial edit) leaves the main context in a half-finished state. Restarting a sub-agent is cheap; restarting the main session is expensive.

The Phase 100 SPX vol session shipped 11 rounds inline — it worked, but the main orchestrator was holding ~150KB of round-by-round detail by R10 that an isolated agent could have dropped after returning a one-paragraph summary.

## What to isolate

Two natural seams per round:

1. **Phase C (review dispatch + parse + landed review file).** Orchestrator hands off to an isolated sub-agent that: (a) calls the per-CLI dispatcher script, (b) polls the resulting PID, (c) parses raw output into the cleaned `*-REVIEW-Rn.md`, (d) returns a structured summary (verdict + catch counts split by severity + list of objective vs judgment-call catches).

2. **Phase D (Opus integration + DEVIATIONS write).** Orchestrator hands off to a separate isolated sub-agent that: (a) reads the review file + the artifact under convergence, (b) for each catch verifies primary sources, (c) applies edits, (d) writes `DEVIATIONS-FROM-REVIEW-Rn.md`, (e) returns a structured summary (catches integrated vs pushed back + the verdict to display to the operator).

Each isolated agent gets only the artifacts it strictly needs:

- Phase C agent: dispatcher script path, PLAN.md path, GENESIS.md + CONTEXT.md paths (and the linked RESEARCH.md if PLAN.md depends on it), output review file path. Does NOT need prior round reviews — anchoring-free dispatch.
- Phase D agent: review file path, artifact path, GENESIS.md + CONTEXT.md (so verification understands operator quality bar), prior DEVIATIONS docs (so it knows the integration discipline pattern). Does NOT need prior raw review files.

## When to skip isolation

For loops you expect to run 1-3 rounds, inline orchestration is fine — the agent-spawn overhead (~30s per spawn × 2 phases × N rounds) is not worth the context savings. The break-even is around round 4-5 of a planned long loop, or any round where the orchestrator's context is already heavily loaded with other work.

## Spawn pattern

Phase C — review dispatch in an isolated agent:

```
Agent({
  description: "R{N} review dispatch + parse",
  subagent_type: "general-purpose",
  prompt: "Phase C of convergence loop round {N}. Run the dispatcher script at {dispatcher_path} with these args: round={N}, artifact={artifact_path}, genesis={genesis_path}, context={context_path}, output={review_file_path}. The script returns a PID. Poll the PID until it exits (use Bash run_in_background with `until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done`). When codex finishes, parse the raw output at /tmp/codex-r{N}-raw-output.txt — strip session header (everything before first 'codex' line) and footer ('tokens used' onwards) — write the cleaned review to {review_file_path}. Return a STRUCTURED SUMMARY only: (1) headline verdict (REVISE_NEEDED or ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS), (2) catch counts by severity (HIGH/MED/LOW for both disagreements and augmentations), (3) for each catch: severity + one-line summary + classification (objective claim vs judgment call vs self-evident error) + primary source URL if cited. DO NOT include the full review body in the response — that's what the file is for. Keep response under 600 words."
})
```

Phase D — Opus integration in an isolated agent:

```
Agent({
  description: "R{N} integrate + DEVIATIONS",
  subagent_type: "general-purpose",
  prompt: "Phase D of convergence loop round {N}. Read {review_file_path} and the artifact at {artifact_path}. For each catch in the review:
  - Objective claim (paper ID, date, abstract content, definition, DOI, etc.): WebFetch / WebSearch the primary source. Verify the reviewer's claim before integrating.
  - Judgment call (rhetorical phrasing, ranking, framing): form your own view. If you disagree with the reviewer after consideration, push back rather than capitulate.
  - Self-evident error (internal inconsistency, broken link): grep + fix.
  Apply edits to {artifact_path} via Edit (preferred — targeted) or Write (only for full rewrites). Update the artifact's header round number and add a row to its convergence sign-off table.
  Write {deviations_file_path} documenting EVERY catch: verification method, outcome (integrated / reframed / pushed back), rationale if pushed back. Use the format and tone of {prior_deviations_doc_path} (load this so you match the audit-trail style).
  Return a STRUCTURED SUMMARY only: (1) catches integrated count, (2) catches pushed back count + reasoning, (3) any catches that surfaced new methodology-critical content the orchestrator should know about, (4) recommendation for next round (continue / soft-converge / escalate). Keep response under 800 words."
})
```

Both agents run in foreground when the orchestrator needs the result before proceeding (Phase C → Phase D dependency). For very long loops, Phase C and Phase D of consecutive rounds can be pipelined — Phase D of round N runs in parallel with Phase C of round N+1 — but only after the orchestrator has confirmed the artifact is in a stable state.

## What the orchestrator keeps

After both phases of a round complete, the orchestrator should retain only:

- One row in the trajectory table: `R{N}: {disagreements_count}D / {augmentations_count}A / {high_count} HIGH`
- The verdict (REVISE_NEEDED or CONVERGED)
- A pointer to the round's review file + DEVIATIONS doc (for if-asked recall)
- Any methodology-critical content the integration agent surfaced

The full per-round detail lives on disk in the review + DEVIATIONS docs. The orchestrator no longer needs to carry it. This is what makes long convergence loops sustainable.

## Tradeoff worth naming

Agent isolation costs ~30-60s per round in spawn overhead and adds a layer of indirection that complicates debugging when something goes wrong (the orchestrator sees a structured summary, not the agent's full thinking). For high-stakes long loops where the artifact under convergence is going to be load-bearing for downstream work, the tradeoff is worth it. For short ad-hoc loops, inline orchestration is simpler and faster.
