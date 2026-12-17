"""Compile iOS app-icon appearance variants and install their native metadata.

The icon must be an appearance-aware AppIcon rendition in Assets.car. Registering
separate PNGs as alternate icons does not make SpringBoard switch appearance.
"""

from pathlib import Path
import argparse
import json
import plistlib
import shutil
import subprocess
import tempfile


ICON_NAME = "AppIcon"


def write_catalog(root: Path, catalog: Path) -> None:
    """Normalize the original artwork to the 1024 px iOS icon source size."""
    icon_set = catalog / (ICON_NAME + ".appiconset")
    icon_set.mkdir(parents=True, exist_ok=True)
    entries = []
    for filename, source_name, dark in (
        ("SpaceWarpLight.png", "space-warp-icon-light.png", False),
        ("SpaceWarpDark.png", "space-warp-icon.png", True),
    ):
        source = root / "mobile/assets/branding" / source_name
        if not source.is_file():
            raise FileNotFoundError(f"Missing icon appearance artwork: {source}")
        subprocess.run(
            ["sips", "-z", "1024", "1024", str(source), "--out", str(icon_set / filename)],
            check=True, stdout=subprocess.DEVNULL,
        )
        entry = {"filename": filename, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
        if dark:
            entry["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
        entries.append(entry)
    (icon_set / "Contents.json").write_text(json.dumps({
        "images": entries, "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")
    (catalog / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")


def validate_metadata(metadata: dict) -> None:
    for key in ("CFBundleIcons", "CFBundleIcons~ipad"):
        primary = metadata.get(key, {}).get("CFBundlePrimaryIcon", {})
        if primary.get("CFBundleIconName") != ICON_NAME or not primary.get("CFBundleIconFiles"):
            raise ValueError(f"actool did not provide the appearance-aware primary icon for {key}")


def validate_renditions(renditions: list[dict]) -> None:
    icons = [item for item in renditions if item.get("Name") == ICON_NAME]
    dark = [item for item in icons if item.get("Appearance") == "UIAppearanceDark"]
    light = [item for item in icons if item.get("Appearance", "UIAppearanceAny") == "UIAppearanceAny"]
    if not dark or not light:
        raise RuntimeError("Compiled AppIcon must include both light and dark renditions")
    # The default and dark artwork must remain distinct after native compilation.
    dark_hashes = {item.get("SHA1Digest") for item in dark if item.get("SHA1Digest")}
    light_hashes = {item.get("SHA1Digest") for item in light if item.get("SHA1Digest")}
    if not dark_hashes or not light_hashes or dark_hashes == light_hashes:
        raise RuntimeError("Compiled AppIcon appearances do not contain distinct artwork")


def compile_icons(root: Path, output: Path) -> dict:
    """Compile and validate in a fresh directory, never reusing a stale Assets.car."""
    catalog = root / "build/oct04-update/SpaceWarpIcons.xcassets"
    write_catalog(root, catalog)
    output.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="space-warp-icons-", dir=output.parent) as temporary:
        compiled = Path(temporary)
        partial_info = compiled / "icon-info.plist"
        command = [
            "xcrun", "actool", str(catalog), "--compile", str(compiled),
            "--platform", "iphoneos", "--minimum-deployment-target", "15.0",
            "--app-icon", ICON_NAME, "--target-device", "iphone", "--target-device", "ipad",
            "--output-partial-info-plist", str(partial_info),
            "--output-format", "human-readable-text", "--warnings", "--notices",
        ]
        result = subprocess.run(command, text=True, capture_output=True)
        (output / "actool.log").write_text(result.stdout + result.stderr)
        if result.returncode:
            raise RuntimeError(
                "Native icon appearance compilation failed; refusing a standalone-icon fallback. "
                f"See {output / 'actool.log'}"
            )
        assets = compiled / "Assets.car"
        if not assets.is_file() or not assets.stat().st_size:
            raise RuntimeError("actool produced no Assets.car; automatic icon appearance is unavailable")
        metadata = plistlib.loads(partial_info.read_bytes())
        validate_metadata(metadata)
        inspection = subprocess.run(
            ["xcrun", "assetutil", "--info", str(assets)],
            check=True, text=True, capture_output=True,
        )
        renditions = json.loads(inspection.stdout)
        validate_renditions(renditions)
        (output / "asset-info.json").write_text(inspection.stdout)
        for resource in compiled.iterdir():
            if resource.is_file():
                shutil.copy2(resource, output / resource.name)
        return metadata


def package_icons(root: Path, app: Path, info: dict) -> str:
    output = root / "build/oct04-update/native-icons"
    metadata = compile_icons(root, output)
    for resource in output.iterdir():
        if resource.name == "Assets.car" or (resource.name.startswith(ICON_NAME) and resource.suffix == ".png"):
            shutil.copy2(resource, app / resource.name)
    # Replace the whole dictionaries so old registered alternates cannot mask the
    # single appearance-aware primary icon. Keep the compiler's exact PNG names.
    for key in ("CFBundleIcons", "CFBundleIcons~ipad"):
        info[key] = metadata[key]
    for key in ("CFBundleIconFiles", "CFBundleIconFile", "CFBundleIconName", "CFBundleAlternateIcons"):
        info.pop(key, None)
    return ICON_NAME


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    destination = args.output or args.root / "build/oct04-update/native-icons"
    compile_icons(args.root, destination)
    print(f"Compiled light and dark {ICON_NAME} into {destination / 'Assets.car'}")
