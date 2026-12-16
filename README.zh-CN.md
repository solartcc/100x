# 100x

[English](README.md) · [工作流程](plugins/100x/skills/100x/SKILL.md) · [MIT 许可](LICENSE)

**大胆假设，小心求证，最后收敛成能落地的方案。**

遇到耗时太长、成本太高的问题，让 Codex 先找找哪些工作可以省掉。100 倍是用来打开思路的目标。实际能提升多少，要靠测量。

## 安装 Codex 插件

准备好 [Codex CLI](https://developers.openai.com/codex/cli/) 和 Git，在终端执行下面两行命令。

```sh
codex plugin marketplace add solartcc/100x
codex plugin add 100x@solartcc
```

在你的项目里新开一个 Codex 会话，告诉它现状、目标和不能牺牲的条件。

```text
$100x:100x 现在提一次 PR 要等 20 分钟，能不能压到 5 分钟以内？
测试一个都不能少，也不能加机器。先看 CI 配置。
```

<details>
<summary>想直接用 <code>$100x</code>？</summary>

也可以单独安装 Skill。以下命令适用于 macOS 和 Linux，在空目录里执行一次即可。如果已经存在同名 Skill，命令会停下，保留原文件。

```sh
git clone --depth 1 https://github.com/solartcc/100x.git &&
mkdir -p "$HOME/.agents/skills" &&
test ! -e "$HOME/.agents/skills/100x" &&
test ! -L "$HOME/.agents/skills/100x" &&
cp -R 100x/plugins/100x/skills/100x "$HOME/.agents/skills/"
```

新开会话，试试 `$100x 在保证搜索结果实时性的前提下，把搜索 P95 耗时减半。` 单独复制的 Skill 不会随插件更新。

</details>

## 能拿到什么

1. **大胆假设。** 沿着完整流程看一遍，找出能省掉、复用或推迟的工作。
2. **小心求证。** 让独立的验证者回到源码、配置和原始数据里找反例。缺少独立验证的想法会标为待验证。
3. **给出方案。** 按收益、成本和风险排序，告诉你证据在哪、还有什么不确定、下一步怎么测。到这里先停下，等你选方案。

举个例子，假设两个 CI 任务都花了 4 分钟构建同一个产物。

| 发现 | 下一步 |
| --- | --- |
| 两个任务都在构建同一份代码 | 核对工具链、构建参数和输入，确认产物能否复用。 |
| 两个任务并行运行 | 看哪个任务决定最终完成时间。省掉一次构建可能节省机器开销，但等待时间一秒都没少。 |
| 还没有可比的运行记录 | 先把收益标为未实测。算上产物传输时间，再用相同条件做对照。 |

交互模式下，你明确选定方案后，Codex 会先测基线，再改代码并做回归验证。非交互模式只输出方案。

## 工具和数据范围

默认使用 Codex 自身的能力。可选的 [Gemini 探索](plugins/100x/skills/100x/references/runtime-codex.md) 需要 Bash、Git、Python 3.9+ 和配置好的 `agy`。只有明确要求且允许将提示词和所选文件分享给 Gemini 时，才启用这条路径。

脚本会复制指定范围内 Git 可见的普通文件，包括本地改动和未被忽略的未跟踪文件，跳过 Git 元数据和符号链接。请确保范围内没有密钥等敏感信息。快照上限为 20,000 个文件和 512 MiB，副本不提供操作系统级隔离。

## 本地验证

在仓库根目录运行以下命令。第一条用模拟的 `agy` 测试工作流和快照，第二条用 Codex CLI 验证插件安装。

```sh
bash plugins/100x/skills/100x/scripts/tests/test_explore_with_agy.sh
python3 tests/test_install.py
```

灵感来自 [@Khazix0918 的文章](https://x.com/Khazix0918/status/2130126462825243134)。
