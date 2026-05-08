#!/bin/bash
#
# dispatch_gemini_review.sh — fire one round of Gemini review of an artifact
#
# Usage:
#   dispatch_gemini_review.sh <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>
#
# All paths must be absolute. Returns Gemini's PID on stdout.
# Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# Requires `gemini` CLI installed (https://github.com/google-gemini/gemini-cli or equivalent).

set -e

if [ $# -ne 5 ]; then
  echo "usage: $0 <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>" >&2
  exit 2
fi

ROUND_N="$1"
ARTIFACT="$2"
GENESIS="$3"
CONTEXT="$4"
OUTPUT_REVIEW="$5"

# Pre-flight: gemini CLI installed
if ! command -v gemini >/dev/null 2>&1; then
  echo "ERROR: gemini CLI not found in PATH. Install via your preferred Gemini CLI (e.g., 'npm install -g @google/gemini-cli') or use --codex / --claude / local-model flavor instead." >&2
  exit 1
fi

# Validate inputs exist
for f in "$ARTIFACT" "$GENESIS" "$CONTEXT"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: input file not found: $f" >&2
    exit 1
  fi
done

PROMPT_FILE="/tmp/gemini-plan-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/gemini-plan-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/gemini-plan-r${ROUND_N}.pid"

# Build prompt with GENESIS + CONTEXT + ARTIFACT inlined
cat > "$PROMPT_FILE" <<EOF
# Gemini — Round ${ROUND_N} Independent Review

You are Gemini providing an independent fresh-eyes review of a document. Round ${ROUND_N} of a convergence loop.

This is a **fresh independent review** — you have NO memory of prior rounds. That is deliberate: independent fresh-eyes review without anchoring on what prior rounds caught. If you re-surface something prior rounds caught, that means the latest draft did not actually fix it.

You have BOTH JOBS:

- **JOB 1 — Critique the plan as written.** Are tasks ordered correctly given declared dependencies? Are blocking constraints handled? Are reversible vs irreversible steps clearly classified? Does each step have a concrete verify-gate? Is the threat model enumerated? Does the anti-bug checklist reflect prior incidents?
- **JOB 2 — Surface what the planner missed.** Search the codebase, .planning/intel/, memory feedback files, and git log for: (a) implementation patterns elsewhere this plan should mirror, (b) prior incidents the plan ignores, (c) threat-model holes, (d) git-log lessons not referenced. Bring NEW critique angles backed by concrete file:line / commit / intel-file evidence — NOT generic plan advice.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding (in either category) means verdict is \`REVISE_NEEDED\`.

## Project context

The plan operates on a codebase you can inspect. Use that capability — JOB 2 yield comes from concrete evidence, not speculation.

The plan may explicitly contain "drafter priors" labeled as such — estimates / outcome distributions that exist to be tested by execution, NOT to be perfectly justified up front. Flag only if labeling is unclear or priors are unreasonable.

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

cat "$ARTIFACT" >> "$PROMPT_FILE"

cat >> "$PROMPT_FILE" <<EOF
\`\`\`

## Output structure

1. **Headline verdict** — \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\` or \`REVISE_NEEDED\`
2. **Disagreements (JOB 1)** (HIGH/MED/LOW) — quoted text from PLAN + correction + concrete reason
3. **Coverage gaps (JOB 2)** (HIGH/MED/LOW) — what planner missed, classified by source: codebase pattern (file:line), prior incident (intel/memory file), threat-model hole (concrete failure scenario), git-log lesson (specific commit)
4. **Plan-quality table** — per task: ordering OK / dependency named / verify-gate concrete / reversibility classified / threat-modeled
5. **Suggested concrete edits** — exact text changes (current → proposed)

## Tone

Strict peer review. Zero-tolerance. If you find a single sentence whose framing is less than perfectly defensible, flag it. If absolutely nothing is left to flag, return \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\`. Do NOT invent findings to seem thorough.

End with the headline verdict on the LAST line.
EOF

echo "prompt size: $(wc -c < "$PROMPT_FILE") bytes" >&2

# Dispatch Gemini in background
# Adjust the gemini invocation flags to whatever the local Gemini CLI expects.
# Common patterns: `gemini --prompt-file ...`, `gemini chat < ...`, `gemini -p "$(cat ...)"`.
# Below uses stdin-redirection which works with most Gemini CLIs supporting stdin.
gemini < "$PROMPT_FILE" > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

echo "$OUTPUT_REVIEW" > "/tmp/gemini-plan-r${ROUND_N}.output-target"

echo "$PID"
