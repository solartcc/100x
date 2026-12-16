# 100x

[中文](README.zh-CN.md) · [How it works](plugins/100x/skills/100x/SKILL.md) · [MIT](LICENSE)

**What work could we stop doing altogether?** Ask Codex to find a faster or cheaper path, check the assumptions against your code and give you a plan you can act on.

A 100× target helps challenge the design. The actual gain depends on your workload.

## Install the Codex plugin

Run these commands in a terminal with [Codex CLI](https://developers.openai.com/codex/cli/) and Git.

```sh
codex plugin marketplace add solartcc/100x
codex plugin add 100x@solartcc
```

Open a new Codex session in your project. Give it a metric, a target and the constraints that matter.

```text
$100x:100x Our PR checks take 20 minutes. Can we get below 5 minutes
without skipping tests or buying more runners? Start with the CI config.
```

<details>
<summary>Prefer the short command <code>$100x</code>?</summary>

Install the skill on its own. From a fresh directory on macOS or Linux, run the following once. It leaves any existing skill untouched.

```sh
git clone --depth 1 https://github.com/solartcc/100x.git &&
mkdir -p "$HOME/.agents/skills" &&
test ! -e "$HOME/.agents/skills/100x" &&
test ! -L "$HOME/.agents/skills/100x" &&
cp -R 100x/plugins/100x/skills/100x "$HOME/.agents/skills/"
```

Start a new session and try `$100x Cut search p95 latency in half without serving stale results.` This copy is independent of plugin updates.

</details>

## What you get

1. **Explore.** Codex traces the whole path and considers removing, reusing or rescheduling work.
2. **Check.** An independent reviewer looks for counterexamples in the original sources. Ideas that lack independent verification stay unverified.
3. **Decide.** You get ranked options, evidence, risks and the next measurement. Codex stops before editing.

For example, suppose two CI jobs each spend four minutes building the same artifact.

| Finding | What to do next |
| --- | --- |
| Both jobs build the same revision. | Compare toolchains, flags and inputs before sharing the artifact. |
| The jobs run in parallel. | Check the critical path. Removing one build might save compute time with zero change in wall time. |
| No comparable run exists yet. | Keep the gain unmeasured. Time artifact transfer and compare matching runs. |

In an interactive session, approve a specific option when you're ready. The skill captures a baseline before edits and checks regressions afterward. Non-interactive runs end with the plan.

## Tools and data

Codex handles exploration by default. No extra service is required. The optional [Gemini bridge](plugins/100x/skills/100x/references/runtime-codex.md) uses Bash, Git, Python 3.9+ and a configured `agy` CLI. Only request it if you can share the prompt and selected files with Gemini.

The bridge copies Git-visible regular files, including local edits and untracked files that Git does not ignore. It skips Git metadata and symlinks. Keep secrets outside the selected scope. The copy has limits of 20,000 files and 512 MiB. It provides no OS-level isolation.

## Checks

From the repository root, run the workflow and snapshot tests with a fake `agy`, then check plugin installation with Codex CLI.

```sh
bash plugins/100x/skills/100x/scripts/tests/test_explore_with_agy.sh
python3 tests/test_install.py
```

Inspired by [this post by @Khazix0918](https://x.com/Khazix0918/status/2130126462825243134).
