# Bypassing the codex-companion shim for gpt-5.5

## The problem

The `codex:codex-rescue` subagent that ships with the OpenAI Codex Claude Code plugin uses a "companion" shim (`codex-companion.mjs` v1.0.4 as of May 2026) that sends an outdated protocol when communicating with the Codex backend. When you request `model=gpt-5.5`, the backend rejects with HTTP 400:

```
model 'gpt-5.5' requires a newer version of Codex. Please upgrade to the latest app or CLI.
```

Symptoms you'll see:
- Subagent reports `status: completed` but no actual review content was written
- Output file is just the prompt echoed back, no GPT-5.5 response
- Companion's fallback logic tries `o3` next and fails ("not supported with ChatGPT account")

The standalone `codex` CLI (binary at `/opt/homebrew/bin/codex` after `npm install -g @openai/codex`) is at v0.129+ and supports `gpt-5.5` natively. The companion shim is the bottleneck, not the CLI.

## Why this matters

The codex-companion is what `Skill(skill="codex:rescue")` and `Agent(subagent_type="codex:codex-rescue")` invoke under the hood. Both routes are broken for `gpt-5.5`. The fix is to bypass the companion entirely and call the standalone `codex` binary via Bash.

## The bypass pattern

```bash
codex exec -m gpt-5.5 -c model_reasoning_effort=xhigh --sandbox read-only \
  < /tmp/prompt-file.txt \
  > /tmp/output-file.txt 2>&1
```

Key flags:
- `-m gpt-5.5` — the latest frontier model (released April 23, 2026; requires Codex CLI v0.129+)
- `-c model_reasoning_effort=xhigh` — deepest reasoning level (low / medium / high / xhigh; xhigh is what "best of the best" actually means)
- `--sandbox read-only` — review only, no filesystem mutation. Codex still has web search/fetch internally for citation verification.
- File redirection — for prompts >10KB (a PLAN.md plus its CONTEXT/GENESIS plus the linked RESEARCH.md inlined is typically 60-150KB), command-line arg passing fails; redirect from file.

## Background dispatch with `disown`

If you spawn the codex process from inside a `Bash` tool call with `run_in_background: true`, the harness may kill the codex child when the parent shell exits. Use `disown` to detach:

```bash
codex exec -m gpt-5.5 -c model_reasoning_effort=xhigh --sandbox read-only \
  < /tmp/prompt.txt > /tmp/output.txt 2>&1 &
PID=$!
echo $PID > /tmp/codex-rN.pid
disown $PID
```

Then in a separate `Bash` call (with `run_in_background: true`), poll for completion:

```bash
PID=$(cat /tmp/codex-rN.pid)
until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done
SIZE=$(wc -c < /tmp/output.txt)
echo "codex finished: $SIZE bytes"
```

The poll-loop emits one notification when the process exits — you don't have to babysit it.

## Pre-flight setup check

Before any round, verify the local CLI:

```bash
codex --version           # must be >= 0.129.0
codex exec -c sandbox_mode='read-only' "list available models"
# Should list gpt-5.5 with low/medium/high/xhigh reasoning
```

If CLI < 0.129: `npm install -g @openai/codex`, then re-check.

## Codex output cleanup

Codex's raw output starts with session metadata (`OpenAI Codex v...`, `workdir:`, `model:`, etc.) and ends with `tokens used` + token count. To extract just the review content:

```bash
# Strip session header (everything before "codex" line) + footer (tokens used onwards)
awk '/^codex$/{flag=1; next} flag{print}' /tmp/codex-rN-raw-output.txt > /tmp/codex-rN-clean.txt

# Keep only lines before the first "tokens used" sentinel
TOKEN_LINE=$(grep -n "^tokens used" /tmp/codex-rN-clean.txt | head -1 | cut -d: -f1)
if [ -n "$TOKEN_LINE" ]; then
  head -n $((TOKEN_LINE - 1)) /tmp/codex-rN-clean.txt > /path/to/PLAN-REVIEW-Rn.md
else
  cp /tmp/codex-rN-clean.txt /path/to/PLAN-REVIEW-Rn.md
fi
```

## When the upstream plugin is fixed

Watch `~/.claude/plugins/marketplaces/openai-codex/.claude-plugin/marketplace.json` for a version bump above 1.0.4. When upstream supports gpt-5.5, the codex:codex-rescue subagent route should work natively and this bypass becomes unnecessary. Until then, the bypass is the canonical path.
