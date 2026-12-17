# Android native packaging

`tools/package_android.py` runs after Godot exports an APK. It preserves every
`assets/` and `lib/` byte and keeps the package ID and version. It changes only
Android resources and the engine bridge's vibration method:

- A zero-duration request invokes `Vibrator.cancel()` immediately. Positive
  pulses retain Android's modern and legacy vibration APIs and permission checks.
- The system launch surface displays the Mattit Studio mark on opaque black in
  light and dark mode. The game's existing three-second introduction follows
  with the same branding. Android12+ controls its native icon's circular mask
  and timing; the app cannot force that OS-managed surface to cover the screen.
- Android alone enables an opaque Mattit Studio engine boot image to cover the
  renderer-initialization handoff. Its 1.85× artwork layout matches the game's
  introduction. This adds no timed splash; the existing game hold remains three
  seconds. iOS still uses its existing native overlay and no engine boot image.
- Full-colour `night` launcher resources use the dark game icon, while day
  resources use the light icon. The monochrome asset remains for launchers whose
  user selected themed icons. Launcher icon caches may require a launcher refresh
  before showing a changed theme; this differs across Android launchers.

## Build

Use Java21 and the official Apktool3.0.3 JAR from its GitHub release. The script
requires SHA-256 `dbf930b076c6b9be08d57c449cacefc3bdd6b71ebd59b3066fc0e1f5b14f9423`.
The current JAR is in `build/oct31-audit-fixes/android/apktool-3.0.3.jar`.
Choose a fresh work directory on each invocation, and preserve the exported APK.

```sh
export JAVA_HOME=/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
python3 tools/package_android.py exported.apk native-unsigned.apk \
  --apktool build/oct31-audit-fixes/android/apktool-3.0.3.jar \
  --java "$JAVA_HOME/bin/java" --work build/android-native-work
"$ANDROID_HOME/build-tools/36.0.0/zipalign" -f -p 4 native-unsigned.apk SpaceWarp.apk
"$ANDROID_HOME/build-tools/36.0.0/apksigner" sign \
  --ks "$HOME/Library/Application Support/Godot/keystores/debug.keystore" \
  --ks-key-alias androiddebugkey --ks-pass pass:android --key-pass pass:android SpaceWarp.apk
python3 tools/test_android_package.py exported.apk SpaceWarp.apk \
  --sdk "$ANDROID_HOME" --evidence build/android-package-checks.json
```

The verifier needs Pillow and the SDK's command-line tools. The bundled Codex
Python runtime already provides Pillow. It checks the compiled DEX cancellation
branch, both splash themes, day/night icon pixels, signature identity, alignment,
and unchanged game/engine assets. These checks do not replace physical-device
testing of haptics or a particular manufacturer's launcher.

`StudioIcon.png` and the Android engine boot PNG are native-size renderings of
the existing game studio asset, using the game's exact black-background shader.
To rebuild it using the same shader, run Godot with a rendering device:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path mobile \
  --script ../tools/android/render_studio_icon.gd
```

Do not run the older `blank_android_launch.py` on the result; it intentionally
removes the logo and is retained only for historical build reproduction.
