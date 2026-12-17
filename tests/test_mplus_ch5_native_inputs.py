"""只用公开模板和历史回执，验证第五章原生验收输入。"""
import hashlib
import importlib.util
import json
import re
import shutil
import tempfile
import unittest
from pathlib import Path

SKILL = Path(__file__).resolve().parents[1] / "skills" / "mplusautomation-guide"
spec = importlib.util.spec_from_file_location("ch5_inputs", SKILL / "scripts/ch5_native_inputs.py")
ch5 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(ch5)


class ChapterFiveInputsTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for rel in (*ch5.CH5_SCRIPTS, *ch5.TEMPLATES, ch5.SOURCE, ch5.SUPPLEMENT):
            (self.root / rel).parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(SKILL / rel, self.root / rel)
        self.source = self.root / ch5.SOURCE
        self.sidecar = self.root / ch5.SUPPLEMENT

    def test_new_input_set_matches_driver_and_published_scripts(self):
        prepared = ch5.prepare_inputs(self.root)
        self.assertEqual(set(prepared), {"kind", "families", "code_sha256"})
        self.assertEqual(prepared["families"], ["MED", "MODMED"])
        pins = prepared["code_sha256"]
        driver = (self.root / "scripts/test_ch5_native_synthetic_20261105.R").read_text(encoding="utf-8")
        names = re.findall(r"(\w+_template\.txt)\s*=", driver)
        self.assertEqual(len(names), 4)
        self.assertEqual({"assets/ch5/" + name for name in names}, set(ch5.TEMPLATES))
        self.assertEqual(len(pins), 7)
        receipt = json.loads(self.source.read_bytes())
        self.assertTrue(set(ch5.TEMPLATES).isdisjoint(receipt["code_sha256"]))
        for rel in ch5.CH5_SCRIPTS:
            self.assertEqual(pins[rel], receipt["code_sha256"][rel])
        self.assertEqual(ch5.check_supplement(self.root), [])

    def test_lf_and_crlf_checkouts(self):
        expected = ch5.prepare_inputs(self.root)
        for rel in (ch5.SOURCE, *ch5.TEMPLATES, *ch5.CH5_SCRIPTS):
            p = self.root / rel
            p.write_bytes(p.read_bytes().replace(b"\r\n", b"\n").replace(b"\n", b"\r\n"))
        self.assertEqual(ch5.prepare_inputs(self.root), expected)
        self.assertEqual(ch5.check_supplement(self.root), [])

    def test_each_template_change_and_refreshed_supplement_rejected(self):
        original = self.sidecar.read_bytes()
        for rel in ch5.TEMPLATES:
            with self.subTest(rel=rel):
                path = self.root / rel
                before = path.read_bytes()
                path.write_bytes(before + b" ! test")
                self.assertIn(rel, str(ch5.check_supplement(self.root)))
                pins = ch5.prepare_inputs(self.root)["code_sha256"]
                updated = json.loads(original)
                updated["template_sha256"][rel] = pins[rel]
                self.sidecar.write_text(json.dumps(updated), encoding="utf-8")
                self.assertIn("map SHA-256 mismatch", str(ch5.check_supplement(self.root)))
                self.sidecar.write_bytes(original)
                path.write_bytes(before)

    def test_each_missing_pin_rejected(self):
        original = self.sidecar.read_bytes()
        for rel in ch5.TEMPLATES:
            with self.subTest(rel=rel):
                doc = json.loads(original)
                del doc["template_sha256"][rel]
                self.sidecar.write_text(json.dumps(doc), encoding="utf-8")
                self.assertIn(rel, str(ch5.check_supplement(self.root)))

    def test_changed_receipt_cannot_refresh_historical_anchor(self):
        self.source.write_bytes(self.source.read_bytes() + b" ")
        doc = json.loads(self.sidecar.read_bytes())
        doc["source_sha256"] = hashlib.sha256(self.source.read_bytes()).hexdigest()
        self.sidecar.write_text(json.dumps(doc), encoding="utf-8")
        self.assertIn(ch5.SOURCE, str(ch5.check_supplement(self.root)))

    def test_duplicate_or_wrong_shape_or_false_acceptance_rejected(self):
        original = self.sidecar.read_bytes()
        for data in (b'[]', b'{', b'{"kind":"x",' + original[1:],
                     original.replace(b'"pending"', b'"PASS"')):
            with self.subTest(data=data[:25]):
                self.sidecar.write_bytes(data)
                self.assertTrue(ch5.check_supplement(self.root))

    def test_missing_template_blocks_both_paths(self):
        (self.root / ch5.TEMPLATES[0]).unlink()
        self.assertTrue(ch5.check_supplement(self.root))
        with self.assertRaises(ValueError):
            ch5.prepare_inputs(self.root)

    def test_missing_supplement_blocks_only_historical_coverage(self):
        self.sidecar.unlink()
        self.assertTrue(ch5.check_supplement(self.root))
        self.assertEqual(len(ch5.prepare_inputs(self.root)["code_sha256"]), 7)

    def test_other_families_can_keep_the_historical_receipt_after_ch5_migrates(self):
        self.sidecar.unlink()
        self.assertEqual(ch5.check_historical_receipt(self.root), [])
        self.source.write_bytes(self.source.read_bytes() + b" ")
        self.assertTrue(ch5.check_historical_receipt(self.root))
