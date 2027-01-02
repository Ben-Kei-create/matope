import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import merge_volume as merge


class GateTests(unittest.TestCase):
    def test_complete_and_missing_assets(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            bank_art, app_art, bank_audio, app_audio = [root / n for n in ("ba", "aa", "bs", "as")]
            for p in (bank_art, app_art, bank_audio, app_audio):
                p.mkdir()
            word = {"id": "00201", "artwork": "00201_01", "artworks": ["00201_02"],
                    "meanings": [{"exampleJapanese": "例文", "artwork": "00201_03"}]}
            with patch.multiple(merge, BANK_ART=bank_art, APP_ART=app_art, BANK_AUDIO=bank_audio, APP_AUDIO=app_audio):
                self.assertEqual(len(merge.missing_assets([word])), 7)
                for name in merge.artwork_names(word):
                    (bank_art / f"{name}.webp").write_bytes(b"sample")
                for voice in ("trencherd", "barney", "carla"):
                    (bank_audio / voice).mkdir()
                    (bank_audio / voice / f"00201_{voice}.m4a").write_bytes(b"sample")
                    if voice == "trencherd":
                        (app_audio / "examples").mkdir(exist_ok=True)
                        (app_audio / "examples" / f"00201_01_{voice}.m4a").write_bytes(b"sample")
                self.assertEqual(merge.missing_assets([word]), [])
                (bank_art / "00201_02.webp").write_bytes(b"")
                self.assertEqual(len(merge.missing_assets([word])), 1)


if __name__ == "__main__":
    unittest.main()
