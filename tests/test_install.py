"""Install the marketplace in a disposable Codex home without running a model."""

import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class InstallTest(unittest.TestCase):
    def test_install(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp).resolve()
            codex_home = home / "codex"
            codex_home.mkdir()
            tmpdir = home / "tmp"
            tmpdir.mkdir()
            env = dict(os.environ, HOME=str(home), CODEX_HOME=str(codex_home), TMPDIR=str(tmpdir))

            def plugin(*args):
                raw = subprocess.check_output(
                    ["codex", "plugin", *args, "--json"], env=env, cwd=tmp, timeout=45
                )
                return json.loads(raw)

            marketplace = plugin("marketplace", "add", str(ROOT))
            self.assertEqual(marketplace["marketplaceName"], "solartcc")
            result = plugin("add", "100x@solartcc")
            installed = Path(result["installedPath"]).resolve()
            self.assertIn(codex_home, installed.parents)
            entries = plugin("list", "--marketplace", "solartcc")["installed"]
            self.assertIn("100x@solartcc", [e["pluginId"] for e in entries if e["enabled"]])
            manifest = json.loads((installed / ".codex-plugin/plugin.json").read_text())
            self.assertEqual(result["version"], manifest["version"])
            skill = installed / manifest["skills"] / "100x"
            source = ROOT / "plugins/100x/skills/100x"
            for relative in ("SKILL.md", "agents/openai.yaml", "references/runtime-codex.md",
                             "scripts/explore_with_agy.sh", "scripts/run_in_snapshot.py"):
                self.assertEqual((skill / relative).read_bytes(), (source / relative).read_bytes())


if __name__ == "__main__":
    unittest.main(verbosity=2)
