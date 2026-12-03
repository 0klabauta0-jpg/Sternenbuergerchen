import tempfile
import unittest
from pathlib import Path

from run_review2_isolated import create_overlay, ignore_snapshot_entries


class ReviewCacheIsolationTest(unittest.TestCase):
    def test_only_import_payload_is_shared(self):
        with tempfile.TemporaryDirectory(prefix="sb_review_cache_") as folder:
            source = Path(folder).resolve()
            (source / "project.godot").write_text('[application]\nconfig/name="Test"\n[autoload]\n', encoding="utf-8")
            (source / "Assets").mkdir()
            cache = source / ".godot"
            imported = cache / "imported"
            imported.mkdir(parents=True)
            (imported / "payload.res").write_bytes(b"import result")
            (cache / "extension_list.cfg").write_text("fixture", encoding="utf-8")
            (cache / "export_credentials.cfg").write_text("fixture", encoding="utf-8")
            (cache / "completion_snapshots").mkdir()

            project, _ = create_overlay(source, "shared")
            run_cache = project / ".godot"
            self.assertEqual((run_cache / "imported").resolve(), imported.resolve())
            self.assertEqual((run_cache / "imported" / "payload.res").read_bytes(), b"import result")
            self.assertNotEqual(run_cache.resolve(), cache.resolve())
            self.assertFalse((run_cache / "review2_isolation").exists())
            self.assertFalse((run_cache / "completion_snapshots").exists())
            self.assertFalse((run_cache / "export_credentials.cfg").exists())
            metadata = run_cache / "extension_list.cfg"
            metadata.write_text("changed", encoding="utf-8")
            self.assertEqual((cache / "extension_list.cfg").read_text(encoding="utf-8"), "fixture")
            self.assertIn("Assets", ignore_snapshot_entries(str(project), ["Assets", ".godot"]))

            private, _ = create_overlay(source, "private", share_imports=False)
            self.assertFalse((private / ".godot" / "imported").exists())
            self.assertFalse((private / ".godot" / "extension_list.cfg").exists())


if __name__ == "__main__":
    unittest.main()
