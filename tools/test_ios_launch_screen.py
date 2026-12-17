"""Checks the real native launch archive and rejects incompatible templates."""

from pathlib import Path
import plistlib
import struct
import tempfile
import unittest

from ios_launch_screen import (
    IMAGE_NAME, PLATE_PATH, RGB_KEYS, STORYBOARD_NAME, archive_values,
    install_studio_launch, make_studio_nib, validated_studio_plate,
)

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "build/ios-testing/AlienInvasion.app"


@unittest.skipUnless(TEMPLATE.exists(), "Requires exported iOS template")
class LaunchScreenTests(unittest.TestCase):
    def setUp(self):
        self.original = next((TEMPLATE / "Launch Screen.storyboardc").glob("*-view-*.nib")).read_bytes()

    def test_all_color_encodings_black_but_alpha_stays_opaque(self):
        result = make_studio_nib(self.original)
        self.assertEqual(len(result), len(self.original))
        colors = set()
        for key, kind, start, end in archive_values(result):
            if key in RGB_KEYS:
                self.assertEqual(result[start:end], bytes(end - start))
                colors.add(key)
            if key == "NSRGB":
                self.assertEqual(result[start:end], b"0.00 0.00 0.00")
            if key == "UIAlpha":
                self.assertEqual(struct.unpack_from("<f", result, start)[0], 1.0)
            if key == "UIContentMode":
                self.assertEqual(result[start:end], b"\x02")
        self.assertEqual(colors, RGB_KEYS)
        self.assertIn(IMAGE_NAME.encode(), result)
        self.assertNotIn(b"SplashImage", result)

    def test_view_hierarchy_and_other_values_are_unchanged(self):
        result = make_studio_nib(self.original)
        changed = RGB_KEYS | {"NSRGB", "UIContentMode"}
        for key, kind, start, end in archive_values(self.original):
            if key not in changed and self.original[start:end] != b"SplashImage":
                self.assertEqual(result[start:end], self.original[start:end], key)

    def test_system_launch_and_engine_cover_use_identical_studio_artwork(self):
        with tempfile.TemporaryDirectory() as temp:
            app = Path(temp) / "Test.app"
            app.mkdir()
            (app / "Launch Screen.storyboardc").mkdir()
            (app / "Info.plist").write_bytes(plistlib.dumps({"UILaunchScreen": {"UIImageName": "BlackLaunch"}}))
            install_studio_launch(TEMPLATE, app)
            info = plistlib.loads((app / "Info.plist").read_bytes())
            self.assertNotIn("UILaunchScreen", info)
            self.assertEqual(info["UILaunchStoryboardName"], STORYBOARD_NAME)
            system = next((app / f"{STORYBOARD_NAME}.storyboardc").glob("*-view-*.nib"))
            overlay = app / "Launch Screen.storyboardc" / system.name
            self.assertEqual(system.read_bytes(), overlay.read_bytes())
            self.assertEqual(system.read_bytes(), make_studio_nib(self.original))
            self.assertEqual((app / f"{IMAGE_NAME}.png").read_bytes(), PLATE_PATH.read_bytes())
            self.assertEqual(validated_studio_plate(), PLATE_PATH)
            self.assertFalse((app / "BlackLaunch.png").exists())

    def test_incompatible_native_template_is_rejected(self):
        with self.assertRaises(ValueError):
            make_studio_nib(self.original.replace(b"SplashImage", b"ChangedName"))
        altered = bytearray(self.original)
        for key, kind, start, end in archive_values(altered):
            if key == "UIContentMode":
                altered[start:end] = b"\x01"
        with self.assertRaises(ValueError):
            make_studio_nib(bytes(altered))


if __name__ == "__main__":
    unittest.main()
