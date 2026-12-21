"""Read-only review of the actual listing drafts. Does not submit metadata."""
import json
from pathlib import Path
import unittest
import unicodedata

STORE = Path(__file__).resolve().parents[2] / "AppStore"


class ListingTests(unittest.TestCase):
    def test_reviewed_locales_have_no_platform_terms_in_subtitles(self):
        files = list((STORE / "localizations").glob("*.json"))
        self.assertTrue({"cs", "el", "hu", "it", "pl", "pt-PT", "vi", "zh-Hant"} <= {p.stem for p in files})
        for path in files + list((STORE / "experiments").glob("*.json")):
            with self.subTest(locale=path.stem):
                data = json.loads(path.read_text(encoding="utf-8"))
                self.assertEqual(path.stem, data["locale"])
                subtitle = unicodedata.normalize("NFKC", data["subtitle"]).strip()
                self.assertTrue(0 < len(subtitle) <= 30)
                # The November rejection also affects inflections like Maca and Machez.
                self.assertNotIn("mac", subtitle.casefold())
                self.assertNotIn("mac", data["keywords"].casefold().split(","))
                self.assertLessEqual(len(data["keywords"].encode("utf-8")), 100)
                self.assertEqual(data["prices"], "provided_by_storekit_no_change")
