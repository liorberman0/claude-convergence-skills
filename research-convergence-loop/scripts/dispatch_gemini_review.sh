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

PROMPT_FILE="/tmp/gemini-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/gemini-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/gemini-r${ROUND_N}.pid"

# Build prompt with GENESIS + CONTEXT + ARTIFACT inlined
cat > "$PROMPT_FILE" <<EOF
# Gemini — Round ${ROUND_N} Independent Review

You are Gemini providing an independent fresh-eyes review of a document. Round ${ROUND_N} of a convergence loop.

This is a **fresh independent review** — you have NO memory of prior rounds. That is deliberate: independent fresh-eyes review without anchoring on what prior rounds caught. If you re-surface something prior rounds caught, that means the latest draft did not actually fix it.

You have BOTH JOBS:

- **JOB 1 — Fact-check every claim in the document** against primary sources. Verify citations, quantitative claims, dates, DOIs, characterizations of abstracts, definitions.
- **JOB 2 — Independently research the same topic** (academic + practitioner literature) and find what the drafter missed.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding (in either category) means verdict is \`REVISE_NEEDED\`.

## Project context

The doc explicitly contains "drafter priors" labeled as such — these exist to be tested by the downstream plan, NOT to be perfectly cited. Do NOT flag those as fabrications; flag them only if labeling is unclear or the priors themselves are unreasonable.

## Files inlined below

GENESIS, CONTEXT, ARTIFACT.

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
2. **Disagreements** (HIGH/MED/LOW) — quoted text + correction + source
3. **Coverage gaps / Augmentations** (HIGH/MED/LOW) — what the drafter missed + recommended edit
4. **Citation re-verification table** — VERIFIED / MISDATED / CONTRADICTED / OTHER per cited source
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

echo "$OUTPUT_REVIEW" > "/tmp/gemini-r${ROUND_N}.output-target"

echo "$PID"
