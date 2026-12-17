import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import experiment as e


class Playground(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.repo = Path(directory.name).resolve()
        self.file = self.repo / "environment.nix"
        self.file.write_text("        naturalScroll = true;\n")
        self.initial = {"animation": 0.75, "scrolling": True}

    def test_review(self):
        for raw in ("0.75", "0.750"):
            final = dict(self.initial, animation=e.typed("animation", raw))
            self.assertEqual(e.review(self.initial, self.initial, final, []), {})
        changed = dict(self.initial, animation=0.5, scrolling=False)
        self.assertEqual(e.review(self.initial, changed, changed, []), {})
        changes = e.review(self.initial, self.initial, changed, ["gimp", "ed"])
        self.assertEqual(changes, {**changed, "ed": True})
        e.edit(self.repo, {"scrolling": changes["scrolling"]}, self.initial)
        self.assertEqual(self.file.read_text(), "        naturalScroll = false;\n")
        self.assertEqual(list(self.repo.iterdir()), [self.file])

    def test_conditional_and_invalid(self):
        self.file.write_text("        naturalScroll = device.type == \"laptop\";\n")
        with self.assertRaises(SystemExit):
            e.edit(self.repo, {"scrolling": False}, self.initial)
        for raw in ("nan", "1; builtins.abort 1", "", "-1"):
            with self.assertRaises(SystemExit):
                e.typed("animation", raw)

    def test_early_read_and_links(self):
        with self.assertRaisesRegex(SystemExit, "missing"):
            e.load(self.repo / "missing")
        link = self.repo / "baseline"
        link.symlink_to(self.file)
        with self.assertRaises(SystemExit):
            e.load(link)

    def test_stale_baseline(self):
        old = {"declared": self.initial, "generation": "old"}
        with self.assertRaisesRegex(SystemExit, "Stale"):
            e.validate(old, self.initial, "new")
        with self.assertRaisesRegex(SystemExit, "Stale"):
            e.validate(old, dict(self.initial, animation=0.5), "old")

    def test_unexpected_mount(self):
        for mount in ("/@home/.playground /other", "/other /home/.playground/sub"):
            with self.assertRaisesRegex(SystemExit, "mounted"):
                e.unmounted(e.ROOT, ["1 2 3 " + mount + " rw"])

    def test_resource_recovery(self):
        # Model the two filesystem transitions without privileges.
        root = self.repo / ".playground"
        manifest = self.repo / "active.json"
        record = {"phase": "creating", "token": "a" * 32}
        stage = self.repo / (".playground-" + record["token"])
        stage.mkdir()
        with patch.object(e, "ROOT", root), patch.object(e, "normal_mount"), \
                patch.object(e, "identity", return_value="original"), patch.object(e.subprocess, "run") as run:
            run.side_effect = InterruptedError
            with self.assertRaises(InterruptedError):
                e.resource(record, manifest, False)
            self.assertEqual(e.load(manifest)["uuid"], "original")
            stage.rename(root)
            e.resource(record, manifest, False)
            self.assertEqual(e.load(manifest)["phase"], "ready")
            with patch.object(e, "identity", return_value="different"), self.assertRaises(SystemExit):
                e.resource(record, manifest, True)
            with patch.object(e, "normal_mount", side_effect=SystemExit), self.assertRaises(SystemExit):
                e.resource(record, manifest, True)
            root.rename(self.repo / "saved")
            root.symlink_to(self.file)
            with self.assertRaises(SystemExit):
                e.resource(record, manifest, True)
            root.unlink()
            (self.repo / "saved").rename(root)
            with self.assertRaises(InterruptedError):
                e.resource(record, manifest, True)
            root.rmdir()
            e.resource(e.load(manifest), manifest, True)
            self.assertFalse(manifest.exists())
            self.assertTrue(self.file.exists())


if __name__ == "__main__":
    unittest.main()
