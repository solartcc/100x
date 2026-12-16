"""Check the distributed instructions and decision example, without calling a model."""

from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[2]
SKILL = (ROOT / "SKILL.md").read_text(encoding="utf-8")
UI = (ROOT / "agents/openai.yaml").read_text(encoding="utf-8")
PHASES = re.split(r"^## Phase \d: ", SKILL, flags=re.MULTILINE)


class WorkflowTest(unittest.TestCase):
    def test_runtime_dispatch(self):
        codex = (ROOT / "references/runtime-codex.md").read_text(encoding="utf-8")
        fallback = next(item for item in codex.split("\n- ") if "100X_SNAPSHOT_LIMIT" in item)
        self.assertRegex(fallback, r"Exit 2.*100X_SNAPSHOT_LIMIT")
        self.assertRegex(fallback, r"(?i)native\s+(exploration|explorers)")
        self.assertRegex(fallback, r"(?i)(original|same)\s+scope")
        agy = (ROOT / "references/runtime-antigravity.md").read_text(encoding="utf-8")
        instruction = " ".join(agy.split("##", 1)[0].split())
        self.assertRegex(instruction, r"(?i)explicit.*(call|invoke) (the )?`swarm`")
        self.assertRegex(instruction, r"(?i)permission.*(unavailable|disallowed).*independent verif")

    def test_explicit_activation(self):
        metadata = SKILL.split("---", 2)[1]
        for trigger in ("/100x", "$100x", "/100x:100x", "$100x:100x"):
            self.assertIn(trigger, metadata)
        self.assertIn("host UI", metadata)
        self.assertIn("reviews or maintenance", metadata)
        self.assertIn("allow_implicit_invocation: false", UI)
        self.assertIn("$100x:100x", UI)

    def test_read_scopes_and_write_scopes(self):
        self.assertEqual(len(PHASES), 6)
        self.assertIn("Overlapping reads", PHASES[2])
        self.assertIn("non-overlapping write scopes", PHASES[5])
        for name in ("codex", "antigravity"):
            adapter = f"references/runtime-{name}.md"
            self.assertIn(adapter, PHASES[1])
            body = (ROOT / adapter).read_text(encoding="utf-8")
            self.assertNotRegex(body.split("## Phase 2")[0], r"non-overlapping|exclusive ownership")

    def test_known_mechanism_without_measurements(self):
        for status in ("CONFIRMED", "REVISED", "REJECTED", "UNVERIFIED"):
            self.assertIn(f"`{status}`", PHASES[3])
        rows = [line.strip().strip("|").split("|") for line in PHASES[4].splitlines()
                if line.strip().startswith("|")]
        headers, _, example = [[cell.strip() for cell in row] for row in rows]
        self.assertEqual(len(headers), len(example))
        proposal = dict(zip(headers, example))
        self.assertEqual(proposal["Mechanism"], "CONFIRMED")
        for metric in ("Baseline", "Estimated gain", "Ceiling"):
            self.assertEqual(proposal[metric], "unknown")
        self.assertEqual(proposal["Measured gain"], "not measured")
        self.assertIn("UNVERIFIED", PHASES[4])
        self.assertNotIn("Verified Gain", PHASES[4])

    def test_approval_and_measurement_order(self):
        gates = " ".join(PHASES[0].split())
        self.assertIn("explicit user approval", gates)
        self.assertIn("non-interactive mode, always end at Phase 3", gates)
        execution = PHASES[5]
        self.assertLess(execution.index("Before editing"), execution.index("Implement only"))
        self.assertLess(execution.index("Implement only"), execution.index("repeat the baseline"))
        self.assertIn("incomparable", execution)


if __name__ == "__main__":
    unittest.main(verbosity=2)
