# Install on your iPhone

The project is in **Documents → Alien Invasion** on this Mac. The current update is **build 18**, with endless-only menus, restored alien gravity exhaust and the Leviathan capital carrier after every five ordinary boss victories. Its frozen game pack is `build/dec03-update/SpaceWarp.pck`.

**Current signing status:** the development profile is valid through **10 December 2026 at 10:16 UTC (12:16 pm Juba)**. The prepared app is `build/dec03-update/SpaceWarp.app`. `build/dec03-update/ios-delivery.json` records the final installation and launch result.

**Latest installation:** build 18 was installed on Mattit on 3 December 2026. Its physical launch has not been rechecked. You selected the simulator for the current review; no phone reconnection is required for that. The project is open in VS Code. The current physical receipt is `build/dec03-update/ios-delivery.json`.

1. Connect **Mattit** to this Mac by USB and unlock it. Accept **Trust This Computer** if asked. Keep the iPhone online so iOS can verify the development profile if needed.
2. In **Documents → Alien Invasion**, double-click **Install on iPhone.command**. This opens Terminal, renews expired signing if needed, installs build 18 and launches it. Preparation uses the frozen game pack; it does not re-export changed game source.
3. Keep the phone unlocked until Terminal confirms installation and launch. If installation succeeds but launch is refused, open **Settings → General → VPN & Device Management**, select the developer profile for Space Warp, and tap **Trust** or **Verify** if offered. Then open Space Warp. Developer Mode must remain enabled.

The installer updates the existing app without deleting its saved progress. Levels have been removed. Infinite flight and tutorial practice remain. After every five ordinary boss victories, Leviathan arrives; defeating it does not advance the ordinary-boss difficulty counter. Settings → Difficulty changes the challenge for your next flight. Desktop gameplay/render checks passed; extended physical playtesting and performance feedback are still needed. Check the delivery receipt for device launch status.

If macOS asks which app should open the `.command` file, choose Terminal. You can also run this directly in Terminal:

```sh
bash "$HOME/Documents/Alien Invasion/Install on iPhone.command"
```

If Terminal reports the phone is unavailable, connect by USB, unlock it, accept Trust This Computer if shown, and rerun the installer. If iOS asks you to verify the developer again, use Settings → General → VPN & Device Management, then rerun or tap the app on the phone. Logs are kept in `build/ios-testing/manual-install/`.

After the profile expires, the installer requests a new profile and re-signs the frozen game pack. To prepare it separately, run `zsh build/dec03-update/prepare-iphone.sh` from the project directory while signed in to Xcode. It is a local development build for the paired iPhone, not an App Store or TestFlight release.

## iPhone simulator

Double-click **Run in iPhone Simulator.command** in the project folder. It opens the prepared **Space Warp Simulator** app on the iPhone 17 Pro simulator. Click and drag to fly and shoot. This preview uses its own local flight record; the physical phone's save is separate. Tutorial practice remains available in Settings.

On this Mac, Godot's iPhone simulator uses Apple's software OpenGL renderer. A cold start took several minutes on the M1 MacBook Air. The simulator preview uses smaller 3D render targets and simpler sky, distortion, fog, exhaust and boss surface effects. Use it to check gameplay and menu flow. Check final art, touch feel, vibrations and frame rate on the physical iPhone.

The simulator apps, source adapter, build logs and review evidence are in `build/dec07-simulator/`. `simulator-delivery.json` records the completed run when available. `preview-source-validation.json` records the unchanged game sources and frozen phone pack.

## Android

The installable build-18 APK is `build/android/SpaceWarp.apk`. Transfer it to your Android phone, open it, and allow installation from the app you used to open the APK if Android asks. It is a debug testing build, not a Play Store release.

No APK AirDrop is performed. The full skipped/remaining list is in `docs/OUTSTANDING-REQUESTS.md`.
