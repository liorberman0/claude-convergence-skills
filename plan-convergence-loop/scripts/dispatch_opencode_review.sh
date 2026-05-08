#!/bin/bash
#
# dispatch_opencode_review.sh — fire one round of OpenCode review of an artifact
#
# Usage:
#   dispatch_opencode_review.sh <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>
#
# All paths must be absolute. Returns OpenCode's PID on stdout.
# Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# Requires `opencode` CLI installed and configured (https://github.com/sst/opencode).
# OpenCode is a wrapper that routes to whatever model is configured — quality depends on
# the underlying model. Useful for testing local OSS reviewer setups.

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

if ! command -v opencode >/dev/null 2>&1; then
  echo "ERROR: opencode CLI not found in PATH. Install per https://github.com/sst/opencode or use --codex / --claude / --gemini flavor instead." >&2
  exit 1
fi

for f in "$ARTIFACT" "$GENESIS" "$CONTEXT"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: input file not found: $f" >&2
    exit 1
  fi
done

PROMPT_FILE="/tmp/opencode-plan-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/opencode-plan-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/opencode-plan-r${ROUND_N}.pid"

cat > "$PROMPT_FILE" <<EOF
# OpenCode — Round ${ROUND_N} Independent Review

Round ${ROUND_N} of a convergence loop. Fresh independent review — you have NO memory of prior rounds.

You have BOTH JOBS:

- **JOB 1 — Critique the plan as written.** Tasks ordered correctly given dependencies? Blocking constraints handled? Reversible vs irreversible classified? Each step has concrete verify-gate? Threat model enumerated? Anti-bug checklist references prior incidents from `.planning/intel/` or memory feedback?
- **JOB 2 — Surface what the planner missed.** Search the codebase, .planning/intel/, memory feedback files, git log for: implementation patterns elsewhere this plan should mirror, prior incidents the plan ignores, threat-model holes, git-log lessons not referenced. Bring NEW critique angles backed by concrete file:line / commit / intel-file evidence — NOT generic advice.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding means verdict is \`REVISE_NEEDED\`.

## Project context

The plan operates on a codebase you can inspect. JOB 2 yield comes from concrete evidence, not speculation.

The plan may contain "drafter priors" labeled as such — these exist to be tested by execution, NOT to be perfectly justified up front. Flag only if labeling is unclear or priors are unreasonable.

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
3. **Coverage gaps (JOB 2)** (HIGH/MED/LOW) — what planner missed, classified by source: codebase pattern (file:line), prior incident (intel/memory file), threat-model hole, git-log lesson (specific commit)
4. **Plan-quality table** — per task: ordering OK / dependency named / verify-gate concrete / reversibility classified / threat-modeled
5. **Suggested concrete edits** — exact text changes (current → proposed)

End with the headline verdict on the LAST line.
EOF

echo "prompt size: $(wc -c < "$PROMPT_FILE") bytes" >&2

# OpenCode invocation — exact flags vary by version. Common patterns:
#   opencode run < prompt.txt
#   opencode chat -p "$(cat prompt.txt)"
# Below uses stdin which the operator can adjust if their OpenCode wants a different invocation.
opencode run < "$PROMPT_FILE" > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

echo "$OUTPUT_REVIEW" > "/tmp/opencode-plan-r${ROUND_N}.output-target"

echo "$PID"
