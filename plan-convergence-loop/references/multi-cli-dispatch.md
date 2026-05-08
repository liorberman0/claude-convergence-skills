# Multi-CLI reviewer dispatch

## Why support multiple reviewers

The convergence loop's discipline (verify-the-reviewer + JOB 2 + anchoring-free + ZERO bar) is reviewer-agnostic. The original Codex+gpt-5.5 pairing happens to be load-bearing for the SPX vol Phase 100 worked example because that's what we tested with — but the architecture works with any frontier reviewer that:

- Can ingest a 100-150KB inlined prompt (GENESIS + CONTEXT + ARTIFACT)
- Has independent web/literature search capability (for JOB 2)
- Returns structured output ending in a verdict sentinel

Different reviewers have different strengths. Operators should pick based on what kind of failure mode they're hedging against.

## Reviewer flavors and tradeoffs

| Flavor | Flag | When to use | Tradeoff |
|---|---|---|---|
| **Codex + gpt-5.5 xhigh (default)** | `--codex` | Convergence-tested baseline. The Phase 100 SPX vol example shipped end-to-end on this combo. xhigh reasoning + JOB 2 surfaced 7 methodology-critical 2024-2026 papers Opus had missed. | Subject to the codex-companion shim issue (see `codex-bypass.md`); requires standalone codex CLI v0.129+. |
| **Gemini** | `--gemini` | Adversarial second opinion — Gemini's training distribution differs from Anthropic + OpenAI, so it surfaces a different prior over what's "obvious." Especially useful when you suspect Codex+gpt-5.5 is missing a class of issue (e.g., Anthropic-favored framing). | Less battle-tested for this specific loop pattern; verbosity can be higher; web-search reliability varies. |
| **Claude (separate session)** | `--claude` | Independence-from-self check. Useful when Opus drafted the artifact AND wants a Claude-flavored fresh-eyes pass — but be aware this is the weakest form of "independence" because both drafter and reviewer share an alignment posture. | Same training distribution as drafter → genuinely independent disagreements are rarer; not a substitute for cross-vendor review. |
| **OpenCode** | `--opencode` | When `opencode` CLI is installed and the operator wants to route reviews through whatever model OpenCode is configured for. Useful for testing local OSS reviewer setups. | OpenCode is a wrapper, not a model — quality depends on what OpenCode is pointed at. |
| **Ollama (local)** | `--ollama` | Cost / data-locality. Reviewer runs on operator's hardware; no API spend; PLAN.md doesn't leave the machine. Right call for sensitive plans (security-critical migrations, plans referencing proprietary architectural details). | Local OSS models (llama, mistral, qwen) are genuinely weaker than frontier models for codebase pattern recognition + cross-file reasoning. JOB 2 yield drops sharply. |
| **LM Studio (local)** | `--lm-studio` | Same locality benefits as Ollama, different runtime. Use whichever is already running on the machine. | Same JOB 2 caveat as Ollama. |
| **llama.cpp (local)** | `--llama-cpp` | Same locality benefits, lowest-overhead runtime. | Same JOB 2 caveat as Ollama. |

## Recommended pairings

- **Highest rigor (irreversible architectural plan / falsification spike / migration that gates weeks of work):** `--codex` first to converge with the canonical pattern. Optionally re-dispatch one round with `--gemini` to catch Anthropic+OpenAI-shared blind spots — Gemini's training distribution differs and may surface plan-ordering or threat-model holes the gpt-5.5 review missed.
- **Lower stakes / faster iteration:** `--codex` only.
- **Sensitive document never leaves machine:** `--ollama` or `--lm-studio` with a 70B+ model. Accept the JOB 2 quality drop.
- **Adversarial double-blind:** `--all` runs every available reviewer in parallel and presents you with N parallel review files. You then integrate the union of their catches. Costs more (multiple API spends + your own integration time) but maximizes catch coverage.

## Per-flavor dispatcher scripts

Each script in `scripts/` is self-contained and follows the same shape:

```
scripts/
├── dispatch_codex_review.sh        # the canonical Codex+gpt-5.5 flavor
├── dispatch_gemini_review.sh
├── dispatch_claude_review.sh
├── dispatch_opencode_review.sh
├── dispatch_ollama_review.sh
├── dispatch_lm_studio_review.sh
└── dispatch_llama_cpp_review.sh
```

All scripts take the same 5 positional arguments:

```bash
dispatch_<flavor>_review.sh <round_n> <artifact_md> <genesis_md> <context_md> <output_review_md>
```

All scripts:

1. Validate inputs exist + the relevant CLI is installed
2. Build a prompt at `/tmp/<flavor>-r{N}-prompt.txt` by inlining GENESIS + CONTEXT + ARTIFACT into the canonical Round-N review template
3. Fire the reviewer in the background, write PID to `/tmp/<flavor>-r{N}.pid`, disown
4. Echo the PID on stdout for the caller to capture
5. The caller polls `until ! ps -p $PID > /dev/null 2>&1; do sleep 30; done` and parses raw output into the cleaned review file

Output cleanup differs slightly per flavor (Codex has a session-header + tokens-used footer; Gemini has different metadata patterns; local models often have minimal cruft). Each script's parser is tuned for its flavor's quirks.

## When to use `--all`

The `--all` mode runs every available reviewer in parallel for the same round. Operator gets N review files (`*-REVIEW-Rn-codex.md`, `*-REVIEW-Rn-gemini.md`, etc.) and integrates the union.

This burns cost + your time but is the strongest form of cross-vendor agreement. Worth it for genuine high-stakes one-shot artifacts (regulatory filings, irreversible architecture decisions, falsification spikes that gate weeks of downstream work). NOT worth it for routine convergence work — diminishing returns kick in after 2 reviewers.

If you do `--all`, the integration phase is more involved: you don't just walk one review's catch list, you walk the UNION of all reviewers' catches, classify which catches are corroborated (multiple reviewers raised the same issue → high signal), and which are reviewer-specific (only one reviewer → judgment call on whether to integrate or push back). Reviewer-specific catches that no other reviewer found are weak signal for objective claims (probably the lone reviewer is wrong) but strong signal for novel JOB 2 yield (the lone reviewer's training distribution surfaced a paper others missed).

## When upstream Codex companion is fixed

If the codex-companion plugin v1.0.5+ ships and supports gpt-5.5, the `--codex` flag can be re-routed through `Skill(skill="codex:rescue")` or `Agent(subagent_type="codex:codex-rescue")` for cleaner integration. Until then, the bypass via direct `codex exec` is the canonical path. See `codex-bypass.md` for the details.
