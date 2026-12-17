# Space Warp branding

`mattit-studio.png` is the user's supplied studio mark, copied unchanged from `DE5017E1-8583-4D80-892F-12C65A9CA1D4.PNG`. The startup scene scales it responsively and blends only its empty outer margins into black. This is the single branded splash: it holds for three seconds before fading into home.

`space-warp-icon.png` was generated with the built-in image generation tool on 4 October 2026 using the actual `assets/ships/player-fighter.png` as its reference. This opaque dark master is preserved. `space-warp-icon-light.png` is its generated pearl-white and icy-blue variant; see [the light icon prompt](light-icon-prompt.md). Packaged builds include light and dark appearances.

`tools/ios_app_icons.py` compiles a native asset catalog containing automatic light/dark icon appearances. Android packaging adds matching night-qualified resources; launcher caches and themed-icon choices remain platform-dependent. The in-game Appearance setting affects controls only.

iOS startup and Godot's native setup cover both display this same Mattit Studio
artwork on opaque black. `tools/ios_launch_screen.py` installs identical branded
views under `MattitStudioLaunchV3.storyboardc` and the engine's hard-coded
`Launch Screen.storyboardc`. `tools/ios/render_launch_plate.gd` renders the exact
runtime texture and shader into the native plate at the matching center and size.
This keeps one continuous presentation while the renderer initializes, avoiding
the white backing that was exposed when the setup cover was absent. Android's native launch resources are branded by `tools/package_android.py`; the old blanking tool is retained only to reproduce historical builds.

Final prompt:

> Create one final 1024x1024 fully opaque square mobile app icon for Space Warp. Reference image is the current player fighter: preserve its distinctive long pointed nose, swept triangular silver and dark navy armor, two side cannons, central blue glass cockpit, electric blue engine fittings. Single ship close top-down, nose toward top center, recognizable whole silhouette inside central 78% of square. Short soft blue exhaust behind it. Background very dark navy space with a luminous blue/violet warp bending a few stars into a broad arc. Cinematic crisp metallic detail, strong silhouette and small-size readability. No text, no letters, no studio logo, no border, no rounded corners, no transparency, no extra ships. This is a finished edge-to-edge icon, not a mockup. Match the actual reference fighter, not a generic new craft.

Home credits the engine with the text “developed with Godot Engine”; no Godot logo is displayed. The retained source logo asset came from https://godotengine.org/assets/press/icon_color.svg, by the Godot Engine contributors, CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). It is not used by the current credit or splash; no endorsement is implied.
