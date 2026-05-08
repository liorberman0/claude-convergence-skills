#!/bin/bash
#
# dispatch_lm_studio_review.sh — fire one round of local LM Studio review of an artifact
#
# Usage:
#   dispatch_lm_studio_review.sh <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>
#
# Env vars:
#   LM_STUDIO_HOST   — default http://localhost:1234
#   LM_STUDIO_MODEL  — default whatever LM Studio has loaded (sent as the OpenAI 'model' field;
#                      LM Studio routes to the currently-loaded model regardless of this value
#                      in most setups, but some versions require a real match)
#
# Returns curl's PID on stdout. Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# IMPORTANT: local OSS models are genuinely weaker than frontier reviewers for citation
# verification + literature search. JOB 2 yield drops sharply. Use for cost / data-locality.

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

LM_STUDIO_HOST="${LM_STUDIO_HOST:-http://localhost:1234}"
LM_STUDIO_MODEL="${LM_STUDIO_MODEL:-local-model}"

# Pre-flight: server reachable
if ! curl -s --connect-timeout 3 "$LM_STUDIO_HOST/v1/models" >/dev/null 2>&1; then
  echo "ERROR: LM Studio server not reachable at $LM_STUDIO_HOST. Open LM Studio, load a model, click 'Start Server'." >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: 'jq' not found in PATH. Install via 'brew install jq' (macOS) or your package manager." >&2
  exit 1
fi

for f in "$ARTIFACT" "$GENESIS" "$CONTEXT"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: input file not found: $f" >&2
    exit 1
  fi
done

PROMPT_FILE="/tmp/lm-studio-plan-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/lm-studio-plan-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/lm-studio-plan-r${ROUND_N}.pid"
REQUEST_FILE="/tmp/lm-studio-plan-r${ROUND_N}-request.json"

cat > "$PROMPT_FILE" <<EOF
# Local model — Round ${ROUND_N} Independent Review

Round ${ROUND_N} of a convergence loop. Fresh independent review — you have NO memory of prior rounds.

You have BOTH JOBS:

- **JOB 1 — Critique the plan as written.** Tasks ordered correctly given dependencies? Blocking constraints handled? Reversible vs irreversible classified? Each step has concrete verify-gate? Threat model enumerated? Note: you do NOT have web access or codebase-read access in this dispatch — fact-check the plan's internal consistency and flag uncertainty about external claims rather than guessing.
- **JOB 2 — Identify what the planner likely missed.** From the GENESIS / CONTEXT inlined below, what threat-model holes / missing verify-gates / unenumerated dependencies / common-pitfall checklists would a senior engineer expect this plan to address? Frame as "the plan should have section X covering Y" — concrete, gap-shaped findings.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding means verdict is \`REVISE_NEEDED\`.

## Project context

You are reviewing a plan, not a research foundation. The plan may explicitly contain "drafter priors" labeled as such — flag only if labeling is unclear or priors are unreasonable.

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
3. **Coverage gaps (JOB 2)** (HIGH/MED/LOW) — what the plan should have but doesn't (threat-model holes, missing verify-gates, unenumerated dependencies, common-pitfall blind spots)
4. **Plan-quality table** — per task: ordering OK / dependency named / verify-gate concrete / reversibility classified / threat-modeled
5. **Suggested concrete edits** — exact text changes (current → proposed)

End with the headline verdict on the LAST line.
EOF

PROMPT_CONTENT=$(cat "$PROMPT_FILE")

jq -n \
  --arg model "$LM_STUDIO_MODEL" \
  --arg prompt "$PROMPT_CONTENT" \
  '{
    model: $model,
    messages: [
      {role: "user", content: $prompt}
    ],
    stream: false,
    temperature: 0.3,
    max_tokens: 16384
  }' > "$REQUEST_FILE"

echo "prompt size: $(wc -c < "$PROMPT_FILE") bytes; model: $LM_STUDIO_MODEL; host: $LM_STUDIO_HOST" >&2

(
  curl -s -X POST "$LM_STUDIO_HOST/v1/chat/completions" \
    -H "Content-Type: application/json" \
    --data-binary "@$REQUEST_FILE" \
    | jq -r '.choices[0].message.content // .'
) > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

echo "$OUTPUT_REVIEW" > "/tmp/lm-studio-plan-r${ROUND_N}.output-target"

echo "$PID"
