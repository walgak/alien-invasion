"""Patch a Godot APK with Space Warp's native Android presentation and haptics.

This is deliberately post-export: Godot's non-Gradle template export otherwise
replaces launcher assets. No game asset or native .so is changed. Run zipalign
and apksigner on the output with the SAME existing development key afterward.
Requires pinned Apktool 3.0.3 and Java 21. See tools/android/README.md.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET
import zipfile

ROOT = Path(__file__).resolve().parent.parent
ANDROID = ROOT / "tools/android"
APKTOOL_SHA256 = "dbf930b076c6b9be08d57c449cacefc3bdd6b71ebd59b3066fc0e1f5b14f9423"
NATIVE_CLASS = "org/godotengine/godot/nativeapi/GodotNativeBridge.smali"
NS = "http://schemas.android.com/apk/res/android"


def run(*args: object) -> None:
    subprocess.run([str(a) for a in args], check=True)


def put_item(style: ET.Element, name: str, value: str) -> None:
    for item in style.findall("item"):
        if item.get("name") == name:
            item.text = value
            return
    ET.SubElement(style, "item", {"name": name}).text = value


def patch_sources(decoded: Path) -> dict:
    bridges = list(decoded.glob("smali*/" + NATIVE_CLASS))
    if len(bridges) != 1:
        raise RuntimeError("Godot native bridge layout changed; inspect before patching")
    bridge = bridges[0]
    text = bridge.read_text()
    pattern = r"(?ms)^\.method private final vibrate\(II\)V\n.*?^\.end method"
    method = re.search(pattern, text)
    if not method or "getVibratorService()Landroid/os/Vibrator;" not in method[0]:
        raise RuntimeError("Unexpected Godot vibration implementation")
    original_hash = hashlib.sha256(method[0].encode()).hexdigest()
    replacement = (ANDROID / "native_vibrate.smali").read_text().rstrip()
    bridge.write_text(text[:method.start()] + replacement + text[method.end():])
    return {"bridge": str(bridge.relative_to(decoded)), "original_vibrate_sha256": original_hash,
            "patched_vibrate_sha256": hashlib.sha256(replacement.encode()).hexdigest()}


def patch_resources(decoded: Path) -> None:
    res = decoded / "res"
    branding = ROOT / "mobile/assets/branding"
    # Godot's exporter can retain this public resource-table entry while
    # omitting the otherwise unused file. Keep it valid in the rebuilt APK.
    adaptive = res / "mipmap-anydpi-v26/icon.xml"
    themed = res / "mipmap-anydpi-v26/themed_icon.xml"
    for values in res.glob("values*/mipmaps.xml"):
        tree = ET.parse(values)
        for item in list(tree.getroot()):
            if item.get("name") == "themed_icon" and item.get("format") == "string":
                tree.getroot().remove(item)
        tree.write(values, encoding="utf-8", xml_declaration=True)
    if adaptive.is_file() and not themed.exists():
        shutil.copyfile(adaptive, themed)
    # Each existing density gets an alternate with the same resource name.
    # Android chooses the dark asset by uiMode; monochrome themed icons remain
    # available when the user has explicitly selected themed launcher icons.
    densities = ("", "-mdpi", "-hdpi", "-xhdpi", "-xxhdpi", "-xxxhdpi")
    for suffix in densities:
        for dark in (False, True):
            folder = res / ("mipmap" + ("-night" if dark else "") + suffix)
            folder.mkdir(exist_ok=True)
            source = branding / ("space-warp-icon.png" if dark else "space-warp-icon-light.png")
            for name in ("icon", "icon_foreground"):
                for old in folder.glob(name + ".*"):
                    old.unlink()
                shutil.copyfile(source, folder / (name + ".png"))
            # Full-square foreground artwork already contains its background.
            # The separate adaptive backing covers only any launcher overscan.
            for old in folder.glob("icon_background.*"):
                old.unlink()
            (folder / "icon_background.xml").write_text(
                '<shape xmlns:android="' + NS + '"><solid android:color="' +
                ("#070C16" if dark else "#D8EEFF") + '" /></shape>\n')
    studio = ANDROID / "StudioIcon.png"
    if not studio.is_file():
        raise RuntimeError("Render tools/android/render_studio_icon.gd before packaging")
    for old in (res / "drawable").glob("splash_icon.*"):
        old.unlink()
    shutil.copyfile(studio, res / "drawable/splash_icon.png")
    # Explicit black in every configuration prevents day-mode platform white.
    for styles in res.glob("values*/styles.xml"):
        tree = ET.parse(styles)
        for style in tree.getroot().findall("style"):
            name = style.get("name")
            if name == "GodotAppSplashTheme":
                put_item(style, "windowSplashScreenBackground", "#FF000000")
                put_item(style, "android:colorBackground", "#FF000000")
                put_item(style, "android:windowBackground", "@drawable/space_warp_native_launch")
                put_item(style, "windowSplashScreenAnimatedIcon", "@drawable/splash_icon")
                put_item(style, "android:statusBarColor", "#FF000000")
                put_item(style, "android:navigationBarColor", "#FF000000")
                if "v31" in styles.parent.name:
                    put_item(style, "android:windowSplashScreenBackground", "#FF000000")
                    put_item(style, "android:windowSplashScreenAnimatedIcon", "@drawable/splash_icon")
                    put_item(style, "android:windowSplashScreenBrandingImage", "@null")
            elif name == "GodotAppMainTheme":
                put_item(style, "android:colorBackground", "#FF000000")
                put_item(style, "android:windowBackground", "@drawable/space_warp_native_launch")
                put_item(style, "android:statusBarColor", "#FF000000")
                put_item(style, "android:navigationBarColor", "#FF000000")
        ET.indent(tree, space="    ")
        tree.write(styles, encoding="utf-8", xml_declaration=True)
    (res / "drawable/space_warp_native_launch.xml").write_text(
        '<layer-list xmlns:android="' + NS + '">\n'
        '  <item><shape><solid android:color="#FF000000" /></shape></item>\n'
        '  <item android:gravity="center" android:width="288dp" android:height="288dp" android:drawable="@drawable/splash_icon" />\n'
        '</layer-list>\n')


def preserve_game(source: Path, rebuilt: Path, output: Path) -> dict:
    counts = {"assets_preserved": 0, "native_libraries_preserved": 0}
    with zipfile.ZipFile(source) as original, zipfile.ZipFile(rebuilt) as patched, zipfile.ZipFile(output, "w") as result:
        for entry in patched.infolist():
            if entry.filename.startswith(("assets/", "lib/", "META-INF/")):
                continue
            result.writestr(entry, patched.read(entry))
        for entry in original.infolist():
            if entry.filename.startswith(("assets/", "lib/")):
                result.writestr(entry, original.read(entry))
                counts["assets_preserved" if entry.filename.startswith("assets/") else "native_libraries_preserved"] += 1
    # Do not call the APK ready unless the engine and exact game pack survived.
    with zipfile.ZipFile(source) as original, zipfile.ZipFile(output) as result:
        for entry in original.infolist():
            if entry.filename.startswith(("assets/", "lib/")):
                if original.read(entry) != result.read(entry.filename):
                    raise RuntimeError("Changed game/engine data: " + entry.filename)
    return counts


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--apktool", type=Path, required=True)
    parser.add_argument("--java", default="java")
    parser.add_argument("--work", type=Path, required=True)
    args = parser.parse_args()
    if args.source.resolve() == args.output.resolve():
        raise SystemExit("Keep the original export; choose a separate output")
    if hashlib.sha256(args.apktool.read_bytes()).hexdigest() != APKTOOL_SHA256:
        raise SystemExit("Apktool checksum mismatch; expected the official 3.0.3 release")
    args.work.mkdir(parents=True, exist_ok=True)
    decoded = args.work / "decoded"
    if decoded.exists():
        raise SystemExit("Work directory contains a decoded APK; use a fresh work directory")
    run(args.java, "-jar", args.apktool, "d", "--no-assets", "-o", decoded, args.source)
    evidence = patch_sources(decoded)
    patch_resources(decoded)
    rebuilt = args.work / "rebuilt.apk"
    run(args.java, "-jar", args.apktool, "b", decoded, "-o", rebuilt)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    evidence.update(preserve_game(args.source, rebuilt, args.output))
    evidence.update({"source": str(args.source.resolve()), "output": str(args.output.resolve()),
                     "apktool_sha256": APKTOOL_SHA256,
                     "source_sha256": hashlib.sha256(args.source.read_bytes()).hexdigest(),
                     "output_sha256": hashlib.sha256(args.output.read_bytes()).hexdigest(),
                     "signed": False, "physical_device_tested": False})
    (args.work / "native-package-evidence.json").write_text(json.dumps(evidence, indent=2) + "\n")
    print("Native Android fixes prepared; zipalign and sign with the existing key:", args.output)


if __name__ == "__main__":
    main()
