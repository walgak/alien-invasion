"""Native icon regressions: reject static icons and retain both iOS appearances."""

from pathlib import Path
import copy
import json
import plistlib
import tempfile
import unittest
from unittest.mock import patch

from ios_app_icons import compile_icons, package_icons, validate_metadata, validate_renditions, write_catalog


ROOT = Path(__file__).resolve().parents[1]
METADATA = {
    "CFBundleIcons": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon60x60"], "CFBundleIconName": "AppIcon"}},
    "CFBundleIcons~ipad": {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["AppIcon60x60", "AppIcon76x76"], "CFBundleIconName": "AppIcon"}},
}


class NativeIconTests(unittest.TestCase):
    def test_both_catalog_sources_are_real_1024_pixel_pngs(self):
        with tempfile.TemporaryDirectory() as temporary:
            catalog = Path(temporary) / "Icons.xcassets"
            write_catalog(ROOT, catalog)
            icon_set = catalog / "AppIcon.appiconset"
            entries = json.loads((icon_set / "Contents.json").read_text())["images"]
            self.assertEqual(len(entries), 2)
            for entry in entries:
                png = (icon_set / entry["filename"]).read_bytes()
                self.assertEqual(png[:8], b"\x89PNG\r\n\x1a\n")
                self.assertEqual(int.from_bytes(png[16:20], "big"), 1024)
                self.assertEqual(int.from_bytes(png[20:24], "big"), 1024)
            self.assertNotIn("appearances", entries[0])
            self.assertEqual(entries[1]["appearances"], [{"appearance": "luminosity", "value": "dark"}])

    def test_standalone_png_metadata_is_rejected(self):
        metadata = copy.deepcopy(METADATA)
        del metadata["CFBundleIcons"]["CFBundlePrimaryIcon"]["CFBundleIconName"]
        with self.assertRaises(ValueError):
            validate_metadata(metadata)
        validate_metadata(METADATA)

    def test_catalog_needs_distinct_dark_and_light_icon_renditions(self):
        light = {"Name": "AppIcon", "SHA1Digest": "LIGHT"}
        dark = {"Name": "AppIcon", "Appearance": "UIAppearanceDark", "SHA1Digest": "DARK"}
        validate_renditions([light, dark])
        with self.assertRaises(RuntimeError):
            validate_renditions([light, {"Appearances": {"UIAppearanceDark": 1}}])
        with self.assertRaises(RuntimeError):
            validate_renditions([light, dict(dark, Name="OtherImage")])
        with self.assertRaises(RuntimeError):
            validate_renditions([light, dict(dark, SHA1Digest="LIGHT")])

    def test_package_replaces_stale_car_and_alternate_metadata(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "build/oct04-update/native-icons"
            output.mkdir(parents=True)
            (output / "Assets.car").write_bytes(b"verified appearance catalog")
            (output / "AppIcon60x60@2x.png").write_bytes(b"compiled icon")
            (output / "actool.log").write_text("compile details")
            app = root / "SpaceWarp.app"
            app.mkdir()
            (app / "Assets.car").write_bytes(b"old Godot catalog")
            info = {"CFBundleIcons": {"CFBundleAlternateIcons": {"SpaceWarpDark": {}}},
                    "CFBundleIconFiles": ["SpaceWarpLightIcon"], "CFBundleDisplayName": "Space Warp"}
            with patch("ios_app_icons.compile_icons", return_value=METADATA):
                self.assertEqual(package_icons(root, app, info), "AppIcon")
            self.assertEqual(info["CFBundleIcons"], METADATA["CFBundleIcons"])
            self.assertEqual(info["CFBundleIcons~ipad"], METADATA["CFBundleIcons~ipad"])
            self.assertNotIn("CFBundleIconFiles", info)
            self.assertNotIn("CFBundleAlternateIcons", info["CFBundleIcons"])
            self.assertEqual((app / "Assets.car").read_bytes(), b"verified appearance catalog")
            self.assertFalse((app / "actool.log").exists())
            self.assertEqual(info["CFBundleDisplayName"], "Space Warp")

    def test_missing_runtime_does_not_reuse_stale_compiled_catalog(self):
        from subprocess import CompletedProcess
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "compiled"
            output.mkdir()
            (output / "Assets.car").write_bytes(b"old static icon")
            failure = CompletedProcess([], 1, "No available simulator runtimes", "")
            with patch("ios_app_icons.write_catalog"), patch("ios_app_icons.subprocess.run", return_value=failure):
                with self.assertRaisesRegex(RuntimeError, "refusing a standalone-icon fallback"):
                    compile_icons(root, output)
            self.assertIn("No available simulator runtimes", (output / "actool.log").read_text())


if __name__ == "__main__":
    unittest.main()
