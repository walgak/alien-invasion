# Native launch screen

UIKit startup, Godot native setup, and the runtime splash show the same Mattit
Studio artwork on opaque black. The game holds the mark for three seconds after
startup and fades into home. There is no Godot artwork or second splash design.

`ios_launch_screen.py` installs both `MattitStudioLaunchV3.storyboardc` (the OS
launch surface) and `Launch Screen.storyboardc` (Godot's hard-coded loading
cover). Their compiled view NIBs are identical. Removing the engine cover exposes
its initially transparent rendering view and the SwiftUI host's light backing
while project setup consumes its first display callbacks, causing a white flash.
Keep the studio cover present until `godotViewFinishedSetup` removes it immediately
before the first game render. The versioned system name and build number also
invalidate the older launch presentation.

`StudioPlate.png` is rendered from the supplied logo with the **same** Godot
`studio_splash.gdshader` used by `startup_splash.gd`. It is opaque RGB, not a new
interpretation of the logo. Its 1179 × 3000 black canvas places the logo at 1.85
times the canvas width, matching the runtime layout. The native image view uses
aspect fill: portrait iPhones scale by width and crop only the empty vertical
margins, keeping the logo centered at the same size. The packaging helper checks
SHA-256 hashes of the source logo, shader, and plate so stale artwork fails closed.

Regenerate the plate from the repository root with a graphical Godot renderer:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path mobile --script ../tools/ios/render_launch_plate.gd
python3 tools/test_ios_launch_screen.py
```

The fixed-length archive edit validates the entire key/value table, changes all
six float/double RGB values plus the archived RGB string to zero, preserves alpha
1, changes the image reference to `StudioPlate`, and sets its content mode to
aspect fill. The hierarchy, constraints, and other values remain unchanged. An
unknown template fails packaging instead of shipping uncertain native artwork.
The equivalent Interface Builder source is `MattitStudioLaunchV3.storyboard`.

Apple's launch-screen keys:
https://developer.apple.com/documentation/bundleresources/information-property-list/uilaunchscreen

Automatic light/dark Home Screen icon variants require an appearance-aware
`AppIcon` rendition in `Assets.car`. Standalone PNGs and registered alternate
icons cannot express automatic appearance selection. `ios_app_icons.py` now
normalizes both artwork sources to 1024 × 1024, compiles their catalog using
`actool`, verifies that the compiled catalog includes `UIAppearanceDark`, and
packages the compiler's exact `CFBundleIcons` and `CFBundleIcons~ipad` metadata.
Both primary entries contain `CFBundleIconName = AppIcon`.

The full `Assets.car` replaces the old Godot catalog. The old standalone icon
metadata and `SpaceWarpDark` alternate registration are removed. Compilation
fails visibly if a native runtime is absent or if dark renditions are missing;
it never silently falls back to a static icon.

Run `python3 tools/ios_app_icons.py` to compile without packaging a signed app.
Run `python3 tools/test_ios_app_icons.py` for the native packaging regressions.
Compiled output is under `build/oct04-update/native-icons/` (including compiler
log and `asset-info.json` inspection). Catalog source is under
`build/oct04-update/SpaceWarpIcons.xcassets/`.

On iOS 18 or later, the system selects these icon appearances according to the
Home Screen icon customization setting. “Automatic” follows the device's light
and dark appearance; a user-selected fixed Light or Dark icon style stays fixed.
The game's Settings → Appearance changes in-game controls and does not override
that Home Screen preference.
https://developer.apple.com/documentation/xcode/configuring-your-app-icon

`build_native_host.py` relinks the exported Godot host with
`SpaceWarpHaptics.m`. Keep this executable when packaging: copying the original
export's executable would lose immediate cancellation of active haptic players.
The adapter tracks a bounded set of players and stops them on zero-duration
requests or when the application resigns active.

`tools/package_ios.py` accepts explicit `--template`, `--native-host`, `--pack`,
`--profile`, `--build`, and `--output` arguments. It assembles the app in a staging
directory, requires verified native icon appearances, includes both studio launch
surfaces, and copies the renewed profile. It removes the stale signature; sign
and verify the resulting app with the matching development identity before
installing it. Keep the template and delivery output in separate directories.
