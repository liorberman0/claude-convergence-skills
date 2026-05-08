#!/bin/bash
#
# dispatch_codex_review.sh — fire one round of GPT-5.5 (xhigh) review of RESEARCH.md
#
# Usage:
#   dispatch_codex_review.sh <round_n> <research_md> <genesis_md> <context_md> <output_review_md>
#
# All paths must be absolute. Output review is written to <output_review_md> after codex finishes.
# Returns codex's PID on stdout. Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# Bypasses the codex-companion shim (broken for gpt-5.5 as of May 2026) — calls codex CLI directly.

set -e

if [ $# -ne 5 ]; then
  echo "usage: $0 <round_n> <research_md> <genesis_md> <context_md> <output_review_md>" >&2
  exit 2
fi

ROUND_N="$1"
RESEARCH="$2"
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
for f in "$RESEARCH" "$GENESIS" "$CONTEXT"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: input file not found: $f" >&2
    exit 1
  fi
done

PROMPT_FILE="/tmp/codex-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/codex-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/codex-r${ROUND_N}.pid"

# Build prompt with GENESIS + CONTEXT + RESEARCH inlined
cat > "$PROMPT_FILE" <<EOF
# GPT-5.5 (xhigh) — Round ${ROUND_N} Independent Review of RESEARCH.md v${ROUND_N}

You are GPT-5.5 with xhigh reasoning effort. Round ${ROUND_N} of a research convergence loop.

This is a **fresh independent review** — you have NO memory of prior rounds. That is deliberate: independent fresh-eyes review without anchoring on what prior rounds caught. If you re-surface something prior rounds caught, the latest draft did not actually fix it.

You have BOTH JOBS:

- **JOB 1 — Fact-check every claim in RESEARCH.md** against primary sources. Verify citations, quantitative claims, dates, DOIs, SSRN IDs, characterizations of abstracts, definitions.
- **JOB 2 — Independently research the same topic** (recent academic + practitioner literature) and find what Opus missed.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding (in either category) means verdict is \`REVISE_NEEDED\`.

## Project context

The doc is a **research foundation** — NOT a publishable academic paper. It explicitly contains "Opus priors" labeled as such — these exist to be tested by the downstream plan, NOT to be perfectly cited. Do NOT flag those as fabrications; flag only if labeling is unclear or priors are unreasonable.

## Files inlined below

GENESIS, CONTEXT, RESEARCH.md.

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

## RESEARCH.md (v${ROUND_N} — under review)
\`\`\`markdown
EOF

cat "$RESEARCH" >> "$PROMPT_FILE"

cat >> "$PROMPT_FILE" <<EOF
\`\`\`

## Output structure

1. **Headline verdict** — \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\` or \`REVISE_NEEDED\`
2. **Disagreements** (HIGH/MED/LOW) — quoted text + correction + source
3. **Coverage gaps / Augmentations** (HIGH/MED/LOW) — papers Opus missed + recommended edit
4. **Citation re-verification table** — VERIFIED / MISDATED / CONTRADICTED / OTHER per cited source
5. **Suggested concrete edits** — exact text changes (current → proposed)

## Tone

Strict peer review. Zero-tolerance. If you find a single sentence whose framing is less than perfectly defensible, flag it. If absolutely nothing is left to flag, return \`ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS\`. Do NOT invent findings to seem thorough.

End with the headline verdict on the LAST line.
EOF

echo "prompt size: $(wc -c < "$PROMPT_FILE") bytes" >&2

# Dispatch codex with direct invocation (bypassing companion)
codex exec -m gpt-5.5 -c model_reasoning_effort=xhigh --sandbox read-only \
  < "$PROMPT_FILE" > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

# Caller will poll PID and parse $RAW_OUTPUT into $OUTPUT_REVIEW after completion
# Save the parse path so caller can do post-processing
echo "$OUTPUT_REVIEW" > "/tmp/codex-r${ROUND_N}.output-target"

echo "$PID"
