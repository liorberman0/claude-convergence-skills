#!/bin/bash
#
# dispatch_claude_review.sh — fire one round of Claude review (separate session) of an artifact
#
# Usage:
#   dispatch_claude_review.sh <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>
#
# All paths must be absolute. Returns Claude CLI's PID on stdout.
# Caller polls completion with:
#   until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
#
# IMPORTANT: This dispatches a SEPARATE Claude CLI session, not the current orchestrator's session.
# The point is to get a fresh-eyes review unanchored from the orchestrator's context.
# Use case: "I drafted this with Opus; let me have a separate Claude session review it."
# Recognize the limitation: same training distribution as drafter → genuinely independent
# disagreements are rarer than cross-vendor (--codex / --gemini). Not a substitute for cross-vendor.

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

# Pre-flight: claude CLI installed
if ! command -v claude >/dev/null 2>&1; then
  echo "ERROR: claude CLI not found in PATH. Install Claude Code per https://docs.anthropic.com/en/docs/claude-code." >&2
  exit 1
fi

# Validate inputs exist
for f in "$ARTIFACT" "$GENESIS" "$CONTEXT"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: input file not found: $f" >&2
    exit 1
  fi
done

PROMPT_FILE="/tmp/claude-r${ROUND_N}-prompt.txt"
RAW_OUTPUT="/tmp/claude-r${ROUND_N}-raw-output.txt"
PID_FILE="/tmp/claude-r${ROUND_N}.pid"

# Build prompt with GENESIS + CONTEXT + ARTIFACT inlined
cat > "$PROMPT_FILE" <<EOF
# Claude — Round ${ROUND_N} Independent Review (separate session)

You are Claude in a separate session from whoever drafted the artifact below. Round ${ROUND_N} of a convergence loop.

This is a **fresh independent review** — you have NO memory of prior rounds AND no access to the drafter's context. That is deliberate: independent fresh-eyes review without anchoring.

**Important caveat for self-awareness:** the drafter is also Claude (Opus). The convergence value of a same-vendor review is weaker than cross-vendor (Codex+gpt-5.5 / Gemini). You and the drafter share an alignment posture, training distribution, and likely failure modes. Compensate by being aggressively skeptical and especially vigilant for blind spots that Anthropic-trained models share — e.g., over-cautious framing, deference to authority, smoothing-over of genuine contradictions in the literature.

You have BOTH JOBS:

- **JOB 1 — Fact-check every claim in the document** against primary sources. Verify citations, quantitative claims, dates, DOIs, characterizations of abstracts, definitions. Use WebFetch / WebSearch.
- **JOB 2 — Independently research the same topic** and find what the drafter missed. Search recent academic + practitioner literature.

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

# Dispatch Claude CLI in non-interactive print-mode (-p) with stdin
# `claude -p "<prompt>"` runs one-shot; here we pipe the prompt via stdin.
# --print prints to stdout and exits.
claude -p < "$PROMPT_FILE" > "$RAW_OUTPUT" 2>&1 &
PID=$!
echo "$PID" > "$PID_FILE"
disown $PID

echo "$OUTPUT_REVIEW" > "/tmp/claude-r${ROUND_N}.output-target"

echo "$PID"
