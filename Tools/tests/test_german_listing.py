"""Read the actual German store assets without Apple credentials or network access."""
import json
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[2] / "AppStore" / "experiments"


class GermanListingTests(unittest.TestCase):
    def setUp(self):
        self.copy = json.loads((ROOT / "de-DE.json").read_text(encoding="utf-8"))

    def test_metadata(self):
        self.assertEqual(self.copy["locale"], "de-DE")
        for field, limit in dict(name=30, subtitle=30, description=4000,
                                 promotionalText=170, whatsNew=4000).items():
            with self.subTest(field=field):
                self.assertTrue(0 < len(self.copy[field].strip()) <= limit)
        terms = self.copy["keywords"].casefold().split(",")
        self.assertEqual(len(set(terms)), len(terms))
        self.assertTrue(all(len(t) > 2 and t == t.strip() for t in terms))
        self.assertLessEqual(len(self.copy["keywords"].encode("utf-8")), 100)

    def test_german_screenshot_order_and_rgb(self):
        directory = ROOT / "de-DE" / "screenshots"
        shots = self.copy["screenshots"]
        self.assertEqual([s["filename"] for s in shots], sorted(p.name for p in directory.glob("*.png")))
        self.assertTrue(1 <= len(shots) <= 10)
        images = set()
        for shot in shots:
            with self.subTest(file=shot["filename"]):
                image = (directory / shot["filename"]).read_bytes()
                self.assertNotIn(image, images)
                images.add(image)
                self.assertEqual(image[:16], b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR")
                self.assertEqual(struct.unpack(">IIBB", image[16:26]), (1280, 800, 8, 2))
                self.assertRegex(shot["captureSHA256"], r"^[0-9a-f]{64}$")
                self.assertTrue(1 <= len(shot["headline"].split()) <= 6)
                self.assertTrue(1 <= len(shot["subline"].split()) <= 12)
