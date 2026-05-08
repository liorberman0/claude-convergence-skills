# Prompt templates for GPT-5.5 round dispatch

## The canonical Round-N review prompt

This is the prompt template that worked across SPX vol Phase 100 R1-R6. It encodes the dual mandate (fact-check + independent research), the "fresh memory" framing, and the Opus-priors discipline.

Replace `{N}`, `{topic}`, `{operator_quality_bar}`, and the inlined GENESIS/CONTEXT/RESEARCH content with the project-specific values.

```
# GPT-5.5 (xhigh) — Round {N} Independent Review of RESEARCH.md v{N}

You are GPT-5.5 with xhigh reasoning effort. Round {N} of a research convergence loop on {topic}.

This is a **fresh independent review** — you have NO memory of prior rounds. That is deliberate: independent fresh-eyes review without anchoring on what prior rounds caught. If you re-surface something prior rounds caught, that means the latest draft did not actually fix it.

You have BOTH JOBS:

- **JOB 1 — Fact-check every claim in RESEARCH.md** against primary sources. Verify citations, quantitative claims, dates, DOIs, SSRN IDs, characterizations of abstracts, definitions.
- **JOB 2 — Independently research the same topic** (recent {time_window} academic + practitioner literature on {topic_keywords}) and find what Opus missed.

Convergence target: BOTH zero disagreements AND no coverage gaps. Single LOW-severity finding (in either category) means verdict is `REVISE_NEEDED`.

## Project context

The doc is a **research foundation** — NOT a publishable academic paper. Operator's quality bar: "{operator_quality_bar}".

The doc explicitly contains "Opus priors" labeled as such — these exist to be tested by the downstream plan, NOT to be perfectly cited. Do NOT flag those as fabrications; flag them only if labeling is unclear or the priors themselves are unreasonable.

## Files inlined below

GENESIS (project origin), CONTEXT (scope), and RESEARCH.md (under review).

## GENESIS.md
```markdown
{inlined GENESIS content}
```

## CONTEXT.md
```markdown
{inlined CONTEXT content}
```

## RESEARCH.md (v{N} — under review)
```markdown
{inlined RESEARCH content}
```

## Output structure

1. **Headline verdict** — `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` (lock-ready) or `REVISE_NEEDED`
2. **Disagreements** (HIGH/MED/LOW) — quoted text + correction + source
3. **Coverage gaps / Augmentations** (HIGH/MED/LOW) — papers/findings Opus missed + recommended edit
4. **Citation re-verification table** — VERIFIED / MISDATED / CONTRADICTED / OTHER per cited source
5. **Suggested concrete edits** — exact text changes (current → proposed)

## Tone

Strict peer review. Zero-tolerance — if a single sentence's framing is less than perfectly defensible, flag it. If absolutely nothing is left to flag, return `ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS` and let the loop terminate. Do NOT invent findings to seem thorough — the convergence event is real if and only if you genuinely have nothing to add.

End with the headline verdict on the LAST line of your response.
```

## Why each section matters

**"Fresh memory" framing.** Codex doesn't actually have memory between sessions — but explicitly stating this prevents the model from soft-anchoring on phrasing patterns it might recognize from training data. Reinforces independent fresh-eyes posture.

**Dual mandate (JOB 1 + JOB 2).** Without JOB 2, GPT-5.5 xhigh becomes a pure citation auditor and 80% of its capability is wasted. JOB 2 is what surfaces the methodology-critical 2024-2026 papers Opus missed (in SPX vol example: Dew-Becker/Giglio VRP decline, Albers/Kestner VIX1D overnight bias, Cboe SPOTVOL/LTV, Papagelis/Dotsis overnight-vs-intraday VRP).

**"Opus priors" exemption.** Without this, GPT-5.5 will flag every quantitative range or outcome estimate as "unsourced fabrication." The whole point of the falsification spike is to TEST those priors against data. Tell the reviewer to flag only unreasonable priors or unclear labeling, not the existence of priors.

**ZERO_DISAGREEMENTS_AND_NO_COVERAGE_GAPS sentinel.** Codex's output ends with this string when convergence is reached. The drafter scans the LAST line of the review file to detect convergence. Without a structured sentinel, parsing convergence is brittle.

**"Do NOT invent findings to seem thorough."** Frontier models have a tendency to over-deliver — without this clause, GPT-5.5 may invent marginal complaints to look diligent. The convergence event has to be genuinely permitted to happen.

## Build script template

Save the build/dispatch logic as a temp shell script — that way the heredoc cat patterns inline GENESIS+CONTEXT+RESEARCH cleanly:

See `scripts/dispatch_codex_review.sh` in this skill for the canonical implementation.
