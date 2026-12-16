# Antigravity Runtime Adapter (App & `agy` CLI)

When the user explicitly invokes this skill in Antigravity (including
`/100x:100x`), call the `swarm` tool to coordinate read-only
exploration and independent verification within host permissions. If the
tool is unavailable or disallowed, use native read-only explorers and an
independent verifier under the main skill's evidence rules. Keep print mode
at the Phase 3 stop.

## Swarm Coordination Contract

- **Name the swarm** immediately: `swarm{action:"title", title:"100x: <goal>"}`.
- **Show the board**: On the turn you create the swarm (and when asked for
  status), place the exact `open_board` value from the latest `add`/`status`
  result on its own line at the end of your reply.
- **Coordinator stays lightweight**: Delegate technical reading and editing to
  workers; wait for parallel workers via `swarm_wait` and collect results with
  `read_board` before transitioning phases.
- **Self-contained handoff file**: Newly added workers start with blank context
  and see only the board and their brief. Before Phase 2, consolidate Phase 1
  hypotheses, original scope, questions and constraints into
  `<artifact_dir>/100x-phase1-audit.md` (preferred, outside Git)
  or pass them in a self-contained verifier brief when no separate artifact
  directory is available. Include the exact path if a file is used.
- **Worker cleanup boundary**: Keep read-only workers idle until no longer
  needed; never `swarm{action:"kill"}` a `workspace: "share"` implementation
  worker until its edits are integrated and verified in the primary workspace.

## Phase 1 Model Selection

1. Call `swarm{action:"models"}` first to inspect available model IDs.
2. Choose the strongest available **Gemini Neon** model (preferring
   `gemini-4-neon-high`, or `gemini-4-neon-xhigh` when the user asks for maximum
   depth; omit `model` if you are already running on Gemini Neon).
3. Assign one Phase 1 question per read-only explorer (`workspace: "inherit"`).
   Overlapping reads are encouraged. Give each the end-to-end goal, scope
   and invariants. Ask for hypotheses, changed work and assumptions. Wait
   for independent answers before comparing them and preparing the handoff.

## Phase 2 Cross-Family Verifier

1. From `swarm{action:"models"}`, choose the strongest available model from a
   **different model family** (prefer latest Claude Opus, e.g.,
   `claude-opus-5-5-high`; fall back to Claude Sonnet if Opus is unavailable,
   and note the substitution).
2. Spawn `name: "skeptic-verifier"` (`workspace: "inherit"`) pointing to the
   Phase 1 handoff. Include the Phase 2 verification rules
   in the brief. Require direct inspection of original sources and separate
   mechanism verdicts from measured gains. If no other family is available,
   use a fresh independent worker and disclose the substitution.

## Phase 4 Execution Options

Offer the executor choice in Phase 3. After explicit approval, save a
comparable baseline before any writes. Assign non-overlapping write scopes
and verify the combined result under the same conditions.

- **Antigravity Swarm workers (default)**: Add non-overlapping workers with
  `workspace: "share"` (using the user's chosen model or Claude Opus for
  high-precision changes).
- **Local `codex` CLI (optional, when requested and available)**: Write one
  scoped task brief per non-overlapping slice (owned files, invariants,
  verification commands) and execute:
  ```bash
  codex exec -C "<repo_root>" -s workspace-write --worktree -o "<summary_file>" - < "<task_brief_file>"
  ```
  Inspect the resulting worktree diff and verify tests/benchmarks before
  integrating changes.
