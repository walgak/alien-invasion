"""Replace Android's system splash artwork with transparency, before signing.

Godot's standard APK template falls back to the game icon when boot splash
artwork is disabled. Keep the existing compiled resource ID and black launch
background, replacing only its image bytes. This leaves the three-second
in-game Mattit Studio introduction as the only branded splash.

Usage: python blank_android_launch.py exported.apk unsigned.apk
Then zipalign and apksigner with the same development key used by Godot.
"""
import io
from pathlib import Path
import sys
import zipfile
from PIL import Image

source, destination = map(Path, sys.argv[1:3])
if source.resolve() == destination.resolve():
    raise SystemExit('Output must be separate from the source APK')
image = io.BytesIO()
Image.new('RGBA', (32, 32), (0, 0, 0, 0)).save(image, format='WEBP', lossless=True)
target = 'res/drawable/splash_icon.webp'
with zipfile.ZipFile(source) as original, zipfile.ZipFile(destination, 'w') as output:
    if target not in original.namelist():
        raise SystemExit('Splash image resource changed; inspect the export template')
    for entry in original.infolist():
        if entry.filename.startswith('META-INF/') and entry.filename.upper().endswith(('.RSA', '.SF', '.MF')):
            continue
        output.writestr(entry, image.getvalue() if entry.filename == target else original.read(entry))
print('Prepared blank Android system launch image:', destination)
