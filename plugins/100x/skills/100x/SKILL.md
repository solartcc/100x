---
name: 100x
description: >-
  Explore order-of-magnitude improvements in performance, cost, size, delivery
  speed or scale through first-principles hypotheses and independent verification.
  Activate only on explicit /100x, $100x, /100x:100x, $100x:100x
  or deliberate selection in the host UI. Continue an explicitly active workflow
  in the same task. Do not activate for mentions, negations, explanations,
  reviews or maintenance of the skill itself.
---

# 100x First-Principles Optimization

Use an ambitious target to expose assumptions. Ask which work could disappear
if you designed the system today under the same constraints. A smaller proven
gain is valuable. Never promise a multiplier. Leave routine tuning, style work
and urgent bug fixes to their normal workflows.

<HARD-GATE>

- Keep the target read-only through Phase 3. No edits to code, configuration or
  CI, no load tests and no changes to external state. Keep temporary handoffs
  separate from the target. Respect host permissions and data-sharing rules.
- Stop after the decision report. Only explicit user approval of specific
  proposals allows Phase 4. In print or non-interactive mode, always end at
  Phase 3. Approval of a measurement alone permits only that measurement.
- Never report a forecast, a static count or a theoretical ceiling as a
  measured improvement.

</HARD-GATE>

## Phase 0: Define the outcome

Identify the target, authorized read scope, end-to-end metric, workload and
success constraints. If the target or an essential constraint is unclear, ask
one focused question. Preserve existing resources, functionality, correctness,
security, stability and maintainability. Surface any proposed changes to these
constraints for a separate decision.

Read only the matching adapter before dispatch:

- **Antigravity App / CLI** — [Swarm coordination](references/runtime-antigravity.md).
- **Codex App / CLI** — [Native exploration and optional Gemini bridge](references/runtime-codex.md).
- **Other hosts** — use native read-only exploration and a separate verifier
  (e.g. `Task tool (Explore)`).

## Phase 1: Explore by question

For a narrow target use one explorer. For a complex system select 2–6 useful
questions within the available budget. Include an end-to-end perspective.
**Overlapping reads are encouraged.** Give explorers different questions about
the same outcome. They may trace the same files across module boundaries
within the approved scope. Reserve exclusive file ownership for Phase 4.

| Lens | Question |
| --- | --- |
| Eliminate work | Which step could disappear while preserving the result? |
| Shift time | Which work could be precomputed, delayed or done on demand? |
| Reuse | Which results could be shared across requests, users or tasks safely? |
| Redesign | Starting from the contract today, which layers or data structures would you replace? |
| Lower bound | Which costs are unavoidable, and what would have to change to remove them? |
| Counterfactual | At 100x load or 1/100th the unit cost, which assumptions break? |

Give each explorer the goal, constraints, read scope and one lens. Ask for
**the hypothesis, the work eliminated or changed, and the assumptions needed
for it to hold**. Include promising leads if already visible. Allow speculative
directions without exact citations, benchmarks or numeric forecasts. Avoid
lengthy experiments and invented numbers. Collect independent answers before
comparing them. Group duplicates by mechanism and retain competing alternatives.

## Phase 2: Independently falsify the proposals

Use a verifier independent of the explorers. Treat their reports as leads.
Give the verifier the original question, scope, constraints and hypotheses.
Have it reopen raw code, configuration, history, logs and metrics directly.
On any host, disclose missing independent verification and mark affected
proposals `UNVERIFIED` until an independent check is possible.

1. Trace the actual path end to end. Cite exact files, symbols and lines or
   the original measurement source. Check preconditions, regressions, costs
   shifted elsewhere and simpler alternatives. Test the strongest counterexample.
2. Separate the **mechanism verdict** from the **size of the gain**:
   - `CONFIRMED` — primary evidence supports the mechanism and its prerequisites.
   - `REVISED` — a narrower or corrected mechanism is supported. State the change.
   - `REJECTED` — primary evidence contradicts the mechanism or a hard constraint.
   - `UNVERIFIED` — decisive evidence is missing. Name the smallest check needed.

   Allow at most one factual follow-up. Keep unresolved mechanisms unverified.
   An optimistic multiplier alone does not invalidate a sound idea.
3. Tag each quantitative claim separately. `[MEASURED]` requires a traceable
   observation with metric, workload, environment and source. `[STATIC]` covers
   countable code or artifact facts. `[HYPOTHESIS]` covers estimates and
   conditional bounds with explicit assumptions. Use **unknown** for missing
   inputs and provide a reproducible way to capture them.
4. Check units, percentiles, warm/cold state, critical path, physical floors
   and overlap between proposals. Never add overlapping savings. Derive a bound
   only when its assumptions are known. Give the baseline command or query,
   regression checks and a comparable validation plan for each viable idea.

Example: a ranking service could compute one shared result per minute if users
see the same ranking and product rules allow that delay. Verify personalization
and freshness first. Even eliminating all sorting takes end-to-end speedup only
to `[HYPOTHESIS] 1 / (1 - 0.20) = 1.25x` if sorting accounts for 20% of serial
latency. Without that share the ceiling is unknown.

## Phase 3: Decision report and mandatory stop

1. **Candidates.** Order viable proposals by expected value, cost and risk.
   Cite the evidence for each verdict. Keep estimates and observations separate.

   | ID / proposal | Mechanism | Evidence | Baseline | Estimated gain | Ceiling | Measured gain | Next check |
   | --- | --- | --- | --- | --- | --- | --- | --- |
   | A / reuse sort result | CONFIRMED | [STATIC] same input sorted twice | unknown | unknown | unknown | not measured | profile sort share under matching load |

   This example illustrates a confirmed code path without timing data.
   Leave measured gain as **not measured** until a comparable before/after
   pair exists. A measured baseline alone is insufficient.
2. **Challenges.** Summarize rejected or revised claims and decisive facts.
   List `UNVERIFIED` proposals separately with missing evidence and the
   minimum measurement or inspection needed. Exclude them from implementation.
3. **Decisions.** Identify trade-offs, missing baselines, proposed checks,
   and the IDs eligible for approval. If nothing qualifies, say so.
   Stop here and wait for the user's selection. Never infer approval from silence.

## Phase 4: Approved changes and measurements

1. **Before editing**, capture and save a reproducible baseline for each
   approved `CONFIRMED` or `REVISED` proposal. Record revision and local changes,
   command, metric, workload, environment, warm-up and sample count. For size
   or deletion targets use comparable artifact or source counts. If a baseline
   cannot be captured, pause that proposal and report the gap.
2. Give parallel implementers **non-overlapping write scopes**. Isolate their
   workspaces or serialize edits to shared files. Implement only approved IDs.
3. Run regression checks and repeat the baseline procedure under matching
   conditions. Have an independent verifier inspect the final diff and raw
   outputs. If results are incomparable, report **not measured** with the
   reason. Report regressions and failed checks even when the metric improves.
4. Report the verified changes, remaining risks and results. Clean up temporary
   workers and artifacts after preserving the evidence. Commit, push or deploy
   only when separately authorized.

   | Metric / workload | Before | After | Delta | Command / evidence | Regression checks |
   | --- | --- | --- | --- | --- | --- |
