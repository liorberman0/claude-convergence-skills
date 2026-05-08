#!/bin/bash
#
# dispatch_codex_review.sh — fire one round of GPT-5.5 (xhigh) review of PLAN.md
#
# Usage:
#   dispatch_codex_review.sh <round_n> <plan_md> <genesis_md> <context_md> <output_review_md>
#
# All paths must be absolute. Output review is written to <output_review_md> after codex finishes.
# Returns codex's PID on stdout. Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# Bypasses the codex-companion shim (broken for gpt-5.5 as of May 2026) — calls codex CLI directly.

set -e

if [ $# -ne 5 ]; then
  echo "usage: $0 <round_n> <plan_md> <genesis_md> <context_md> <output_review_md>" >&2
  exit 2
fi

ROUND_N="$1"
PLAN_MD="$2"
GENESIS="$3"
CONTEXT="$4"
OUTPUT_REVIEW="$5"

# Pre-flight: codex CLI version >= 0.129
CODEX_VERSION=$(codex --version 2>/dev/null | awk '{print $2}')
if [ -z "$CODEX_VERSION" ]; then
  echo "ERROR: codex CLI not found. Run: npm install -g @openai/codex" >&2
  exit 1
fi

# Validate inputs exist
for f in "$PLAN_MD" "$GENESIS" "$CONTEXT"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: input file not found: $f" >&2
    exit 1
  fi
done

PROMPT_FILE="/tmp/codex-plan-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/codex-plan-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/codex-plan-r${ROUND_N}.pid"

# Build prompt with GENESIS + CONTEXT + PLAN inlined
cat > "$PROMPT_FILE" <<EOF
# GPT-5.5 (xhigh) — Round ${ROUND_N} Independent Plan Review

You are GPT-5.5 with xhigh reasoning effort. Round ${ROUND_N} of a plan convergence loop.

This is a **fresh independent review** — you have NO memory of prior rounds. That is deliberate: independent fresh-eyes review without anchoring on what prior rounds caught. If you re-surface something prior rounds caught, the latest draft did not actually fix it.

You have BOTH JOBS:

- **JOB 1 — Critique the plan as written.** Are tasks ordered correctly given declared dependencies? Are blocking constraints handled? Are reversible vs irreversible steps clearly classified? Does each step have a concrete verify-gate (not just "we'll know when it works")? Is the threat model enumerated? Are sentinel cases / red-team scenarios listed? Does the anti-bug checklist reflect prior incidents the project's codebase + intel + memory + git-log document?

- **JOB 2 — Surface what the planner missed.** Search the codebase, .planning/intel/, memory feedback files, and git log for: (a) implementation patterns elsewhere in the codebase this plan should mirror or knowingly diverge from, (b) prior incidents / lessons the plan ignores, (c) threat-model holes the planner didn't enumerate, (d) git-log lessons the plan doesn't reference. Bring NEW critique angles backed by concrete file:line / commit / intel-file evidence — NOT generic plan-improvement advice.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding (in either category) means verdict is \`REVISE_NEEDED\`.

## Project context

The plan operates on a **codebase you can inspect** (read files, grep patterns, check git history). Use that capability — your JOB 2 yield comes from concrete codebase + intel + git-log evidence, NOT speculation.

The plan may explicitly contain "drafter priors" labeled as such — estimates / outcome distributions that exist to be tested by execution, NOT to be perfectly justified up front. Flag only if labeling is unclear or the priors are unreasonable.

## Files inlined below

GENESIS, CONTEXT, PLAN.md.

## GENESIS.md
\`\`\`markdown
EOF

cat "$GENESIS" >> "$PROMPT_FILE"

cat >> "$PROMPT_FILE" <<EOF
\`\`\`

## CONTEXT.md
\`\`\`markdown
EOF

cat "$CONTEXT" >> "$PROMPT_FILE"

cat >> "$PROMPT_FILE" <<EOF
\`\`\`

## PLAN.md (v${ROUND_N} — under review)
\`\`\`markdown
EOF

cat "$PLAN_MD" >> "$PROMPT_FILE"

cat >> "$PROMPT_FILE" <<EOF
\`\`\`

## Output structure

1. **Headline verdict** — \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\` or \`REVISE_NEEDED\`
2. **Disagreements (JOB 1)** (HIGH/MED/LOW) — quoted text from PLAN + correction + concrete reason (codebase evidence / dependency-graph rationale / threat-model gap)
3. **Coverage gaps (JOB 2)** (HIGH/MED/LOW) — what the planner missed, classified by source: codebase patterns (file:line), prior incidents (intel/memory file), threat-model holes (concrete failure scenario), git-log lessons (specific commit)
4. **Plan-quality table** — per task: ordering OK / dependency named / verify-gate concrete / reversibility classified / threat-modeled
5. **Suggested concrete edits** — exact text changes (current → proposed)

## Tone

Strict peer review. Zero-tolerance. If a single sentence's framing is less than perfectly defensible OR a single task's verify-gate is too vague, flag it. If absolutely nothing is left to flag, return \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\`. Do NOT invent findings to seem thorough.

End with the headline verdict on the LAST line.
EOF

echo "prompt size: $(wc -c < "$PROMPT_FILE") bytes" >&2

# Dispatch codex with direct invocation (bypassing companion)
codex exec -m gpt-5.5 -c model_reasoning_effort=xhigh --sandbox read-only \
  < "$PROMPT_FILE" > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

echo "$OUTPUT_REVIEW" > "/tmp/codex-plan-r${ROUND_N}.output-target"

echo "$PID"
