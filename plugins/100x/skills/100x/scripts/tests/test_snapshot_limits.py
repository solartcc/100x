"""Exercise snapshot budgets without actually copying large trees."""

import contextlib
import io
from itertools import repeat
from pathlib import Path
import stat
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import run_in_snapshot as snapshot


class SnapshotLimitsTest(unittest.TestCase):
    def check_sizes(self, sizes, free=1024**3):
        entries = ((None, None, SimpleNamespace(st_mode=stat.S_IFREG, st_size=n)) for n in sizes)
        with patch.object(snapshot, "file_entries", return_value=entries), \
                patch.object(snapshot.shutil, "disk_usage", return_value=SimpleNamespace(free=free)), \
                patch.object(snapshot.os, "statvfs", create=True, return_value=SimpleNamespace(f_frsize=4096)):
            return snapshot.snapshot_limit(None, None, None)

    def test_file_count_is_inclusive(self):
        self.assertIsNone(self.check_sizes(repeat(1, 20_000)))
        self.assertIn("20,000", self.check_sizes(repeat(1, 20_001)))

    def test_limit_applies_to_total_bytes(self):
        half = 256 * 1024**2
        self.assertIsNone(self.check_sizes([half, half]))
        self.assertIn("512 MiB", self.check_sizes([half, half, 1]))

    def test_space_includes_per_file_rounding_and_reserve(self):
        required = 64 * 1024**2 + 2 * 4096
        self.assertIsNone(self.check_sizes([1, 1], required))
        self.assertIn("temp space", self.check_sizes([1, 1], required - 1))

    def test_only_copyable_files_count(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            (root / "file").write_bytes(b"x")
            (root / "link").symlink_to("file")
            (root / "submodule").mkdir()
            names = ["file", "link", "submodule", "deleted"]
            with patch.object(snapshot, "MAX_SNAPSHOT_FILES", 1):
                self.assertIsNone(snapshot.snapshot_limit(root, names, root))

    def test_over_budget_stops_before_copy_hash_and_launch(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            source = root / "source"
            source.mkdir()
            (source / "large").write_bytes(b"data")
            prompt = root / "brief"
            prompt.write_text("Find repeated work", encoding="utf-8")
            error = io.StringIO()
            with patch.object(snapshot, "git", return_value=bytes(source)), \
                    patch.object(snapshot, "source_files", return_value={"large"}), \
                    patch.object(snapshot, "MAX_SNAPSHOT_BYTES", 3), \
                    patch.object(snapshot, "fingerprint") as fingerprint, \
                    patch.object(snapshot.subprocess, "run") as launch, \
                    contextlib.redirect_stderr(error):
                self.assertEqual(snapshot.run(source, prompt, "", "", "agy"), 2)
            self.assertIn("100X_SNAPSHOT_LIMIT", error.getvalue())
            fingerprint.assert_not_called()
            launch.assert_not_called()


if __name__ == "__main__":
    unittest.main(verbosity=2)
