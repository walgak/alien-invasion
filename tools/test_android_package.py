"""Verify the rebuilt, signed APK without claiming physical-device testing."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import zipfile
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent


def output(*args):
    return subprocess.run([str(a) for a in args], check=True, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE).stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("apk", type=Path)
    parser.add_argument("--sdk", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()
    build = args.sdk / "build-tools/36.0.0"
    analyzer = args.sdk / "cmdline-tools/latest/bin/apkanalyzer"
    results = {}

    def check(name, condition):
        results[name] = bool(condition)
        print(("PASS: " if condition else "FAIL: ") + name)
        if not condition:
            raise AssertionError(name)

    original_signature = output(build / "apksigner", "verify", "--print-certs", args.source)
    signature = output(build / "apksigner", "verify", "--print-certs", args.apk)
    certificate = r"certificate SHA-256 digest: ([a-f0-9]+)"
    check("same development signing certificate", re.search(certificate, signature)[1] == re.search(certificate, original_signature)[1])
    output(build / "zipalign", "-c", "-p", "4", args.apk)
    check("APK is aligned and its signature verifies", True)
    original_manifest = output(build / "aapt", "dump", "badging", args.source)
    manifest = output(build / "aapt", "dump", "badging", args.apk)
    check("package identity and version unchanged", original_manifest.splitlines()[0] == manifest.splitlines()[0])
    check("Space Warp launcher label", "application-label:'Space Warp'" in manifest)

    with zipfile.ZipFile(args.source) as original, zipfile.ZipFile(args.apk) as package:
        content = [n for n in original.namelist() if n.startswith(("assets/", "lib/"))]
        check("all game assets and native engine libraries preserved", all(original.read(n) == package.read(n) for n in content))
        for dark in (False, True):
            source = ROOT / "mobile/assets/branding" / ("space-warp-icon.png" if dark else "space-warp-icon-light.png")
            expected = Image.open(source).convert("RGBA").tobytes()
            for density in ("", "-mdpi", "-hdpi", "-xhdpi", "-xxhdpi", "-xxxhdpi"):
                folder = "res/mipmap" + ("-night" if dark else "") + density
                for name in ("icon", "icon_foreground"):
                    actual = Image.open(io.BytesIO(package.read(folder + "/" + name + ".png"))).convert("RGBA").tobytes()
                    check(("dark" if dark else "light") + " " + (density or "default") + " " + name, actual == expected)
        studio = Image.open(io.BytesIO(package.read("res/drawable/splash_icon.png"))).convert("RGBA")
        check("native studio image is opaque", studio.getextrema()[3] == (255, 255))
        check("native studio corners are pure black", all(studio.getpixel(p) == (0, 0, 0, 255) for p in [(0, 0), (863, 0), (0, 863), (863, 863)]))
        check("studio text survives inside Android's circular safe area", studio.crop((144, 288, 720, 576)).convert("RGB").getextrema()[0][1] > 230)
        check("adaptive and themed icon drawables exist", all(n in package.namelist() for n in ["res/mipmap-anydpi-v26/icon.xml", "res/mipmap-anydpi-v26/themed_icon.xml"]))

    resources = output(build / "aapt2", "dump", "resources", args.apk)
    style = resources.split("style/GodotAppSplashTheme PUBLIC", 1)[1].split("    resource ", 1)[0]
    check("both native splash themes explicitly use black", style.count("windowSplashScreenBackground(0x") == 2 and style.count("=#ff000000") >= 6)
    check("both native themes display the studio mark", style.count("=@drawable/splash_icon") >= 3)
    check("Android12 branding-image fallback is disabled", "0x0101062f=@null" in style)
    check("all six night foreground configurations compiled", all("(night" + suffix + ") (file) res/mipmap-night" in resources for suffix in ["", "-mdpi", "-hdpi", "-xhdpi", "-xxhdpi", "-xxxhdpi"]))
    method = output(analyzer, "dex", "code", "--class", "org.godotengine.godot.nativeapi.GodotNativeBridge", "--method", "vibrate(II)V", args.apk)
    cancel = method.index("Landroid/os/Vibrator;->cancel()V")
    positive = method.index("->requestPermission")
    check("zero-duration branch calls Vibrator.cancel before positive pulses", "if-gtz p1" in method[:cancel] and cancel < positive)
    check("positive haptics retain modern and legacy APIs", "createOneShot(JI)" in method and "->vibrate(J)V" in method)
    args.evidence.write_text(json.dumps({"checks": results, "apk_sha256": hashlib.sha256(args.apk.read_bytes()).hexdigest(), "physical_device_tested": False}, indent=2) + "\n")
    print("ANDROID PACKAGE:", len(results), "checks passed")


if __name__ == "__main__":
    main()
