#!/usr/bin/env python3
"""Keep one continuous Mattit Studio launch presentation through UIKit and Godot.

The OS launch storyboard and Godot's hard-coded ``Launch Screen.storyboardc``
loading overlay use the same opaque black Mattit artwork. Retaining that branded
overlay covers Godot's initially transparent view until its first rendered frame.
The game then holds the matching studio mark for three seconds and fades to home.

Without an installed simulator runtime, ibtool cannot compile a new storyboard.
We reuse the shipped compiled view hierarchy and change fixed-length image/color
values and its image content mode, validating the complete NIB archive layout.
"""

from pathlib import Path
import argparse
import hashlib
import json
import plistlib
import shutil
import struct

STORYBOARD_NAME = "MattitStudioLaunchV3"
IMAGE_NAME = "StudioPlate"
ROOT = Path(__file__).resolve().parents[1]
PLATE_PATH = ROOT / "tools/ios/StudioPlate.png"
RGB_KEYS = {"UIRed", "UIGreen", "UIBlue", "UIRed-Double", "UIGreen-Double", "UIBlue-Double"}


def archive_values(data: bytes):
    """Read typed NIBArchive values, retaining their byte ranges for safe edits."""
    if data[:10] != b"NIBArchive":
        raise ValueError("Launch template is not a compiled NIBArchive")
    header = struct.unpack_from("<10I", data, 10)
    if header[:2] != (1, 10):
        raise ValueError(f"Unsupported NIB archive version: {header[:2]}")

    def integer(offset):
        number = shift = 0
        while True:
            byte = data[offset]
            offset += 1
            number |= (byte & 127) << shift
            if byte & 128:
                return number, offset
            shift += 7
            if shift > 63:
                raise ValueError("Invalid NIB integer")

    keys = []
    offset = header[5]
    for _ in range(header[4]):
        length, offset = integer(offset)
        keys.append(data[offset:offset + length].decode("utf-8"))
        offset += length
    if offset != header[7]:
        raise ValueError("Unexpected NIB key table layout")
    values = []
    for _ in range(header[6]):
        key, offset = integer(offset)
        kind = data[offset]
        offset += 1
        start = offset
        if kind in (0, 1, 2, 3, 6, 7, 10):
            offset += {0: 1, 1: 2, 2: 4, 3: 8, 6: 4, 7: 8, 10: 4}[kind]
        elif kind == 8:
            length, start = integer(offset)
            offset = start + length
        elif kind not in (4, 5, 9):
            raise ValueError(f"Unsupported NIB value type {kind}")
        values.append((keys[key], kind, start, offset))
    if offset != header[9]:
        raise ValueError("Unexpected NIB value table layout")
    return values


def make_studio_nib(data: bytes) -> bytes:
    patched = bytearray(data)
    color_keys = set()
    image_count = rgb_count = content_mode_count = 0
    for key, kind, start, end in archive_values(data):
        if key in RGB_KEYS:
            if kind not in (6, 7):
                raise ValueError(f"Unexpected color encoding for {key}")
            patched[start:end] = bytes(end - start)
            color_keys.add(key)
        elif key == "NSRGB":
            if kind != 8 or data[start:end] != b"0.14 0.14 0.14":
                raise ValueError("Unexpected launch background color")
            patched[start:end] = b"0.00 0.00 0.00"
            rgb_count += 1
        elif key == "NS.bytes" and data[start:end] == b"SplashImage":
            patched[start:end] = IMAGE_NAME.encode("ascii")
            image_count += 1
        elif key == "UIContentMode":
            if kind != 0 or data[start:end] != b"\x04":
                raise ValueError("Expected one centered native launch image")
            # Scale the tall portrait plate by screen width, cropping black margins.
            patched[start:end] = b"\x02"  # UIViewContentModeScaleAspectFill
            content_mode_count += 1
    if color_keys != RGB_KEYS or rgb_count != 1 or image_count != 1 or content_mode_count != 1:
        raise ValueError("Native template changed: expected one launch image and one background color")
    result = bytes(patched)
    if len(result) != len(data) or b"SplashImage" in result:
        raise ValueError("Launch patch changed archive layout or retained the old image")
    for key, kind, start, end in archive_values(result):
        if key in RGB_KEYS and any(result[start:end]):
            raise ValueError("Launch background is not black")
        if key == "UIAlpha" and kind == 6 and struct.unpack_from("<f", result, start)[0] != 1.0:
            raise ValueError("Launch background must remain opaque")
    return result


def validated_studio_plate() -> Path:
    metadata = json.loads(PLATE_PATH.with_suffix(".png.json").read_text())
    for key, path in (
        ("logo_sha256", ROOT / "mobile/assets/branding/mattit-studio.png"),
        ("shader_sha256", ROOT / "mobile/shaders/studio_splash.gdshader"),
        ("plate_sha256", PLATE_PATH),
    ):
        if hashlib.sha256(path.read_bytes()).hexdigest() != metadata[key]:
            raise ValueError("Native studio artwork is stale; rerun tools/ios/render_launch_plate.gd")
    png = PLATE_PATH.read_bytes()
    if png[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack_from(">II", png, 16) != (1179, 3000):
        raise ValueError("Unexpected native studio image dimensions")
    if png[25] != 2:
        raise ValueError("Native studio artwork must be opaque RGB")
    return PLATE_PATH


def install_studio_launch(template_app: Path, destination_app: Path):
    source = template_app / "Launch Screen.storyboardc"
    destination = destination_app / f"{STORYBOARD_NAME}.storyboardc"
    view_nibs = list(source.glob("*-view-*.nib"))
    if len(view_nibs) != 1:
        raise ValueError("Expected one view NIB in the native launch template")
    patched_view = make_studio_nib(view_nibs[0].read_bytes())
    plate = validated_studio_plate()
    # Both UIKit startup and Godot setup show the same mark on opaque black.
    # The engine overlay is removed immediately before the first game draw.
    for target in (destination, destination_app / "Launch Screen.storyboardc"):
        shutil.copytree(source, target, dirs_exist_ok=True)
        (target / view_nibs[0].name).write_bytes(patched_view)
    shutil.copy2(plate, destination_app / f"{IMAGE_NAME}.png")
    for old in ("MattitLaunchBlack.storyboardc", "MattitLaunchBlackV3.storyboardc"):
        old_path = destination_app / old
        if old_path.exists():
            shutil.rmtree(old_path)
    old_pixel = destination_app / "BlackLaunch.png"
    if old_pixel.exists():
        old_pixel.unlink()
    info_path = destination_app / "Info.plist"
    info = plistlib.loads(info_path.read_bytes())
    info.pop("UILaunchScreen", None)
    info.pop("UILaunchScreens", None)
    info["UILaunchStoryboardName"] = STORYBOARD_NAME
    info_path.write_bytes(plistlib.dumps(info))
    overlay = destination_app / "Launch Screen.storyboardc" / view_nibs[0].name
    if overlay.read_bytes() != (destination / view_nibs[0].name).read_bytes():
        raise ValueError("System launch and native setup artwork must match")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("template_app", type=Path)
    parser.add_argument("destination_app", type=Path)
    args = parser.parse_args()
    install_studio_launch(args.template_app, args.destination_app)
    print(f"Packaged continuous Mattit Studio native launch: {args.destination_app}")
