#!/bin/bash
#
# dispatch_llama_cpp_review.sh — fire one round of local llama.cpp server review of an artifact
#
# Usage:
#   dispatch_llama_cpp_review.sh <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>
#
# Env vars:
#   LLAMA_CPP_HOST   — default http://localhost:8080
#   LLAMA_CPP_MODEL  — default whatever llama-server has loaded; OpenAI-compatible endpoint
#                      ignores model field on most llama.cpp builds
#
# Returns curl's PID on stdout. Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# Start llama-server with:
#   llama-server -m /path/to/model.gguf -c 32768 --port 8080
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

LLAMA_CPP_HOST="${LLAMA_CPP_HOST:-http://localhost:8080}"
LLAMA_CPP_MODEL="${LLAMA_CPP_MODEL:-local-model}"

# Pre-flight
if ! curl -s --connect-timeout 3 "$LLAMA_CPP_HOST/health" >/dev/null 2>&1 \
  && ! curl -s --connect-timeout 3 "$LLAMA_CPP_HOST/v1/models" >/dev/null 2>&1; then
  echo "ERROR: llama.cpp server not reachable at $LLAMA_CPP_HOST. Start with 'llama-server -m /path/to/model.gguf -c 32768 --port 8080'." >&2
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

PROMPT_FILE="/tmp/llama-cpp-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/llama-cpp-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/llama-cpp-r${ROUND_N}.pid"
REQUEST_FILE="/tmp/llama-cpp-r${ROUND_N}-request.json"

cat > "$PROMPT_FILE" <<EOF
# Local model — Round ${ROUND_N} Independent Review

Round ${ROUND_N} of a convergence loop. Fresh independent review — you have NO memory of prior rounds.

You have BOTH JOBS:

- **JOB 1 — Fact-check every claim in the artifact** against your knowledge. Flag anything you suspect is wrong: citations, quantitative claims, dates, DOIs, characterizations of abstracts, definitions. Note: no web access in this dispatch — fact-check against training knowledge only; flag uncertainty rather than guessing.
- **JOB 2 — Independently identify what the drafter missed.** What concepts, papers, or considerations should appear that don't?

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding means verdict is \`REVISE_NEEDED\`.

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

## ARTIFACT under review (round ${ROUND_N})
\`\`\`markdown
EOF

cat "$ARTIFACT" >> "$PROMPT_FILE"

cat >> "$PROMPT_FILE" <<EOF
\`\`\`

## Output structure

1. **Headline verdict** — \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\` or \`REVISE_NEEDED\`
2. **Disagreements** (HIGH/MED/LOW) — quoted text + correction + (your knowledge of the) source
3. **Coverage gaps / Augmentations** (HIGH/MED/LOW) — what's missing + recommended edit
4. **Citation re-verification table** — VERIFIED / SUSPECTED-WRONG / CANNOT-VERIFY-LOCALLY per cited source
5. **Suggested concrete edits** — exact text changes (current → proposed)

End with the headline verdict on the LAST line.
EOF

PROMPT_CONTENT=$(cat "$PROMPT_FILE")

jq -n \
  --arg model "$LLAMA_CPP_MODEL" \
  --arg prompt "$PROMPT_CONTENT" \
  '{
    model: $model,
    messages: [
      {role: "user", content: $prompt}
    ],
    stream: false,
    temperature: 0.3,
    n_predict: 16384
  }' > "$REQUEST_FILE"

echo "prompt size: $(wc -c < "$PROMPT_FILE") bytes; model: $LLAMA_CPP_MODEL; host: $LLAMA_CPP_HOST" >&2

(
  curl -s -X POST "$LLAMA_CPP_HOST/v1/chat/completions" \
    -H "Content-Type: application/json" \
    --data-binary "@$REQUEST_FILE" \
    | jq -r '.choices[0].message.content // .content // .'
) > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

echo "$OUTPUT_REVIEW" > "/tmp/llama-cpp-r${ROUND_N}.output-target"

echo "$PID"
