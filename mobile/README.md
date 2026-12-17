# Space Warp

A playable Godot project developed from the original Python/Pygame game, focused on infinite flight and practical training. The current build is **18**: levels have been removed from the player-facing game, small-alien gravity exhaust is restored, and Leviathan is a new 3D capital boss after every five ordinary boss victories. Development uses Godot 4.7.2 on macOS.

Earlier build notes below are historical where they mention campaign levels. Old campaign progress is preserved for compatibility. Current installation and native verification status is recorded by the final delivery receipts and `../INSTALL-ON-IPHONE.md`; this README does not claim build 18 has already been installed or physically tested.

Historically, build 14 added explosive comets, the permanently shielded Comet Forge, authored levels 11–20, five independently stored gravity shots, and the remaining audit fixes. Every infinite run starts with ten electron shots. Existing birdlike formations, intent-based warnings, single tap ripples, fog, spherical bosses and the efficient line laser remain. See `../docs/OUTSTANDING-REQUESTS.md` for intentionally skipped and unverified work.


Build 15 introduced the visual remaster: a graphite and ice flight deck, bundled Barlow typography, mission cards, shared directional armor lighting, refined blue ammunition and exhaust, pooled thermal rupture effects, and quieter environments with NASA Blue Marble ocean worlds. Actual game frames and checks are in `../build/nov05-remaster/`. The Android APK is ready; the iPhone app is signed with a renewed development profile. See `../build/nov05-remaster/DELIVERY.md`.

## Play

On this Mac, double-click `Play.command`. Alternatively, import `project.godot` in Godot and press **F5**. No Python packages or third-party Godot plugins are needed.

The current source is a flight playtest. Drag horizontally or vertically in the lower portion of the screen. The camera follows the ship into side wings, each a quarter of a screen wide. Boss warnings mark a temporary one-screen combat area, and scouts escaping through the bottom forfeit their rewards.

From this directory, launch the same controls at the original width with `ALIEN_FLIGHT_WINGS=0 ./Play.command`, or try half-screen wings on both sides with `ALIEN_FLIGHT_WINGS=0.5 ./Play.command`. Records are tracked by both width and difficulty.

Open the **Pilot Log** to review boss encounters and flight feats. Reaching a boss in endless flight unlocks its practice encounter, with triple guns, fresh supplies and the selected difficulty. Practice victories have their own count in the log.

Tap the home screen to start an **infinite run**. The opening gives you a marked weapon carrier, a shooting trio, and a larger flock before randomized waves and rocks build pressure. Your first earned support drop supplies a gun upgrade if the carrier escaped. Clearing a full wave of three or more aliens earns a 150-point bonus. The first-time tutorial teaches flight, scout escapes, emergency weapons, and gravity resistance. Settings also holds the full practical tutorial and written How to play.

From the second wave, at least one alien can shoot, and the chance of additional shooters rises from the first difficulty points. Boss music announces an approaching boss after roughly 40–55 seconds of ordinary endless flight. Victories continue the run with a short recovery. The original three bosses appear before the Comet Forge joins subsequent shuffled sets. After every five ordinary boss victories, Leviathan interrupts the rotation without consuming the pending ordinary boss deck.


| Flight | Objective |
| --- | --- |
| Black hole | Shoot the boss. It fires a fast rift cannon that detonates into a black hole. Tap rapidly to neutralise the pull. |
| White hole | Shoot the boss. It fires a fast rift cannon that detonates into a white hole. Tap rapidly to neutralise the push before reaching an edge. |
| Asteroid forge | Shoot the boss as it pulls rocks from offscreen on attached space-fold strands, then slings them toward the ship. Small, medium, and large rocks take 5, 8, and 12 shots initially. |
| Comet Forge | Detonate a comet while its center is inside the permanent shield and its rim is exposed. Direct weapons cannot hurt the hull. |
| Leviathan capital carrier | After five ordinary victories, break the exposed reactors left → right → center. Read the telegraphed column barrages and use their safe lane. Reactor overloads provide a short pause. |

The original three bosses alternate between aimed volleys and signature specials. After a special resolves, gold brackets mark a short double-damage window once the alien guards are gone. Returning an asteroid into the exposed Asteroid Forge can open the same window. The Comet Forge shield marks comets that can overload it, and its first Normal encounter requires ten valid blasts. After a loss, the flight report shows your score, personal-best change, flight time, boss progress and scout counts.

Black-hole and white-hole attacks begin with a rift cannon fired five times faster than normal boss bullets. The cannon folds space as it travels, then explodes with an original high-to-low sci-fi blast and creates the hole. Nearby attacks keep their base timer; distant black holes receive a finite distance-based capture budget plus three seconds. The asteroid boss warns, then pulls a finite barrage of rocks from offscreen using space-fold strands anchored to its body. Each rock pulls inward, pauses for a brief wind-up, and is slung toward the ship's position at release as its strands fade. The boss waits for the rocks to be dodged or destroyed before resuming normal shots. Damage already dealt to the boss persists between cycles.

**Touch:** hold and drag in the lower flight area to steer and fire; lifting the finger leaves the ship idle. During an unshielded hole attack, lift your finger and tap repeatedly anywhere in the playfield. A shield preserves steering and firing during gravity. The automatic hazard ward deflects incoming threats while steering is unavailable.

Each tap fully cancels the hole's force for a brief beat. Keep tapping to hold the current position exactly. Tapping never pushes the ship away and never recovers ground lost; when the tap window expires, the pull or push resumes at full strength. Each press creates one expanding ripple from the ship. Holding or releasing does not repeat or cancel it. The full collected shield remains visible for its immunity lifetime.

Both gravity holes form in the lower-middle region (28–72% screen width, 57–70% screen height). Cannons aim at a fixed point rather than tracking the ship. A clearance check redirects an unsafe landing before the core opens. White holes push away from their core, usually downward. Any of the four edges can destroy the ship, and surviving each attack schedules a smooth return to cruising height without resetting horizontal position.

**Mouse:** click and drag to steer; click repeatedly to neutralise a hole.

**Keyboard:** arrow keys or A/D to steer; press Space repeatedly to neutralise a hole. P/Esc pauses and resumes. Enter launches a flight. Holding Space does not count as repeated taps.

Pause also activates when the application loses focus. The endless high score saves locally and persists between runs. Settings saves controls for sound, vibration, screen shake, laser brightness, gravity distortion, and control appearance. The pause menu shows only Settings and Home icons; tap elsewhere to resume. There are no accounts, advertisements, analytics, or network requests in the game. Resupply offers are interface previews only.

## Prototype scope

This is a desktop-playable project with mobile input and a portrait layout. It is not an App Store/Google Play release but supports a signed iPhone development installation. Physical-device touch feel, cutouts, interruptions, audio behavior, battery use, and difficulty still need to be tested. An Android debug APK preset uses the local debug keystore; release signing is not configured. The iOS preset exports an Xcode project for development signing with the configured Apple team.

### Special weapons

- **Gravity:** ten eligible kills earn one shot; store up to five. The button shows ready shots and its circular rim fills toward the next. Press to open a three-second targeting window, then tap the upper half to aim, or let it target automatically. A one-third-second muzzle charge precedes launch. Each actual launch spends ten units and preserves the rest; cancellation spends nothing. A nearby shot lasts three seconds. Far shots receive a distance-based capture budget plus three seconds, determined once. Overlapping holes retain the existing merge rules. Hole absorption does not recharge ammunition.
- **Laser:** collect up to 99 charges. Its button selects a ten-second firing budget; lifting the steering finger pauses the clock. Toggle back to the primary guns and resume the same remaining budget later. Expiry restores the previous weapon and never automatically spends another charge.
- **Electron:** start every infinite run and retry with ten shots. Pickups refill the stock up to ten; tutorials retain their staged lesson equipment. A near-instant chain stuns its finite target list, then each target detonates after 0.5 seconds of gameplay time. Pause freezes the delay. Ore is annihilated without fragments; comets still explode but leave no fragments. Ordinary bosses receive one cannon-equivalent hit; the Comet Forge remains immune to direct electron damage.
- **Cannons:** start with 30; drops add five, up to 99. Tapping an enemy fires one homing cannon. With at least five in stock, the button launches a volley at visible small aliens, prioritizing those nearest escape. It spends only the available ammunition needed for their health, accounting for cannons already in flight. Both controls share one inventory. Boss taps also work; only one boss-targeted cannon may be in flight. With no small aliens visible, the button fires one cannon at the boss even with fewer than five remaining.

The primary progression is **single → double → triple → enhanced triple plasma**. All primary bullets travel at 850 units/second with a 0.17-second cadence. Normal bullets deal one damage, enhanced plasma two, and cannons three plus splash within 65 pixels. The continuous laser instantly kills small aliens, deals one boss hit per 0.25 seconds, and reflects away from the player when it touches asteroids. It also pushes asteroids, with a stronger effect on small rocks.

Hull lives have a strict maximum of three; health pickups refill them and weapon upgrades grant no backup life. Alien contact destroys the alien with an electrical discharge and costs one life. Unprotected asteroid contact is an instant loss. Scouts that flee through the bottom leave your hull intact and award no score, gravity charge, or support-drop progress.

Forced gravity tapping automatically supplies a hazard ward that deflects bullets and rocks and zaps nearby small aliens. It does **not** protect from the gravity core or lethal white-hole boundary. A collected ten-second shield also grants gravity immunity, steering and firing, including special weapons. Swarm shields drop at one third the hull-repair rate; bosses always supply a shield. The protected dome zaps a small alien when its silhouette reaches one pixel outside its circumference; swept contact checks run before escape, so a fast ship cannot slip through between frames. The bolt branches from the shield rim. Without protection, the contact zap waits for an actual ram and costs one life. Only asteroids redirected by the player’s hole, shield/ward or laser can damage enemies: small aliens die; bosses take one cannon’s damage, respecting their alien guards. Fragments retain this ownership.

After the last hole closes, a brief bounded thruster recoil precedes smooth recovery to the nearest legal flight position. Recovery waits for all overlapping gravity to end, including when a collected shield is active. Bosses recruit aliens above the midpoint within their combat area. Bosses dodge player event horizons with smooth continuous motion and may retreat above or beside the screen. They keep full hull clearance while fields move or merge, then return smoothly when a safe route opens. Their gravity-only distortion shield does not change ordinary weapon damage.

Final art, difficulty balancing, and store submission remain future work. Hole attacks temporarily replace dragging with tapping; that control switch and the tapping intensity are the main things to playtest. The tap rate and attack timing are tunable in `scripts/boss.gd`.

## Code guide

- `combat_controls.gd`: independent steering/target fingers, special inventories, hazard ward and return bookkeeping.
- `death_visual.gd`, `impact_visual.gd`: textured hull failure, fire, pressure wave and pooled electrical contact effects.

- `game.gd`: run state, input, scoring, spawning, collisions, and app lifecycle.
- `ship.gd`, `enemy.gd`, `projectile.gd`: arcade actors and summoned alien motion.
- `weapon_system.gd`, `pickup.gd`: weapon patterns, upgrade levels, and collectible drops.
- `boss.gd`, `asteroid.gd`: the three boss mechanics and destructible rocks.
- `space_background.gd`, `space_folds.gd`, `shaders/`: layered procedural sky and background refraction. One screen-reading pass combines up to eight object lenses and six strands; actors and HUD render above it. Animation uses game time so pausing also freezes the folds.
- `interface.gd`, `frontend.gd`, `menu_glass.gd`: floating score/pause, circular special-weapon input routing, home/settings pages, and menu glass with external ripples.
- `tutorial.gd`: practical training; `mission_director.gd` remains dormant compatibility code for archived campaign data/tests.
- `boss_artwork.gd`, `boss_core.gd`: progressive hull damage, animated reactors, and the asteroid forge's surviving core.
- `progress.gd`: endless records, training progress, archived campaign records and saved settings in a local ConfigFile.
- `sound.gd`: original, synthesized effects and looping flight and boss music generated in memory, including the rift cannon pitch drop.

The 2D artwork combines detailed raster sprites, procedural rocks, plasma shaders, and fighter-based light/dark app icons. Asset prompts and provenance are recorded alongside the committed images. Original Python artwork and outside sound recordings are not bundled into the Godot game.

## Verification

The headless checks cover run reset, three-life semantics, save/load, swept projectile collisions, steering, pause, touch ownership, both hole failure/survival paths, asteroid damage/destruction, weapon upgrades, special inventories, and endless records. A second check sends events through Godot's GUI/input pipeline. Rendering captures use Godot's actual desktop renderer, including cannon frames and matching hole/asteroid frames with refraction disabled for comparison. Headless checks validate shader syntax but cannot verify GPU output.

From this directory, use a temporary save path ending in `smoke-record.cfg`:

```sh
ALIEN_SAVE_PATH=/tmp/alien-smoke-record.cfg godot --headless --path . --script tests/smoke.gd
ALIEN_SAVE_PATH=/tmp/alien-input-record.cfg godot --headless --path . --script tests/input_flow.gd
ALIEN_SAVE_PATH=/tmp/alien-boss-cycle-record.cfg godot --headless --path . --script tests/boss_cycle.gd
ALIEN_SAVE_PATH=/tmp/alien-hole-physics-record.cfg godot --headless --path . --script tests/hole_physics.gd
ALIEN_SAVE_PATH=/tmp/alien-endless-record.cfg godot --headless --path . --script tests/endless.gd
```

To capture screens, set `ALIEN_CAPTURE_DIR` to an existing output directory and run `tests/capture.gd` with a graphical display. The save override keeps test scores separate from your real records.

Difficulty begins at 1% and rises by one point per ordinary boss defeated; capital victories do not advance it. It changes enemy firing frequency and enemy hole size, while movement, wave timing, bullet speeds, and gravity strength stay constant. Small aliens always take 3 normal bullet damage and show wreckage, then smoke, before exploding. Asteroids begin at 5/8/12 hits by size and gain one hit every two victories. Boss health is five times the original curve: `5 * min(99, floor(100 - 780 / (12 + victories)))`, starting at 175 and capped at 495. Single/double/triple bullets all travel at 850 units/s with a 0.17-second firing interval. Rockets travel at 660 units/s; the ten-second laser instantly kills aliens, pushes asteroids and reflects away from the player, and deals one boss hit per 0.25 seconds. Original flight music switches to boss music during encounters. Planets drift through the sky and are replaced after passing offscreen.

## iPhone development build

The iOS preset uses bundle ID `com.walgak.alieninvasion`. Install the matching Godot iOS export template and Xcode, then run from the repository root:

```sh
mkdir -p build/ios
godot --headless --path mobile --export-debug iOS ../build/ios/AlienInvasion.zip
open build/ios/AlienInvasion.xcodeproj
```

Select your paired iPhone in Xcode and Run. The phone must have Developer Mode enabled and remain unlocked for installation/launch. Wireless deployment works with a paired device on the same network. If a development profile expires, let Xcode renew it with automatic signing before reinstalling. iOS may require trusting the renewed developer profile in Settings → General → VPN & Device Management. Build output is ignored by Git. This is development signing, not an App Store release. See [Godot's iOS export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html).
## Android test APK

The `Android` export preset produces `build/android/SpaceWarp-debug.apk` with package ID `com.walgak.alieninvasion`, ARMv7/ARM64 support, vibration permission and no internet permission. It uses the standard Godot APK template without a custom Gradle build. The patched, aligned, and signed distribution artifact is `build/android/SpaceWarp.apk`.

Install the Android export templates matching the Godot version, a supported Android SDK and JDK. Set their paths and the debug keystore under Godot's **Editor Settings → Export → Android**. From the repository root:

```sh
mkdir -p build/android
godot --headless --path mobile --export-debug Android ../build/android/SpaceWarp-debug.apk
```

An Android device can install the generated debug APK through its normal sideloading workflow. Debug signing is for testing; a private release key and Google Play AAB export are separate release work. Never commit keystores, credentials or generated build output. Exporting an APK does not verify physical-device rendering, touch or haptics.

## Drop progression

Every tenth defeated small alien drops one primary upgrade or support item (hull repair, cannon ammunition, shield). The count continues across regular and summoned swarms; there is no extra first-kill reward or difficulty-based bonus roll. Small aliens never drop laser/electron weapons.

Every boss drops exactly **one special weapon, one gun upgrade, and one shield**. The special is electron with a 30% chance, otherwise laser. Guaranteed rewards replace the oldest uncollected pickup when the bounded pickup pool is full.

Destroying a large asteroid and all of its fragments with primary guns earns one special pickup on the last fragment, using the same electron/laser roll. Primary bullets and enhanced plasma qualify. A non-primary hit anywhere in that family, swallowing, escape or collision removal cancels the bonus for all descendants. Pure deflection does not cancel it. Standalone medium and small rocks cannot earn this reward.

Shooting and explosions use a low-bass palette. Gravity spawns and boss deaths descend to an 18 Hz sub-bass tail with audible harmonics; dedicated impact voices prevent gunfire from interrupting them.

## Presentation and code

Combat remains on a 2D plane. Player, alien and boss artwork is rendered on closed 3D meshes with armor depth, blue/violet engine plasma, and matching weapon hardpoints. Black-hole particles spiral inward; white holes emit them outward, with spin matching the disk. Gravity taps, shields, tethers and screen edges use soft plasma and background refraction rather than line strokes. White departures always release light, including the edge bubble. Rounded iPhone edges use the safe-area geometry; desktop edges remain square.

Player near misses trigger cosmetic 3D dodge poses when an unprotected bullet or asteroid crosses the visible hull but misses the core. A slow swipe produces a tilt; faster, longer swipes produce rolls. The closed 3D fighter retains the original artwork and animated exhaust. These poses never move the collision core, grant immunity, or change gameplay weapon origins.

Ship deaths begin by folding the textured metal inward. Bullets cause a quick buckle; asteroid and alien impacts crush the hull; black holes draw it into the horizon; white holes compress it against the screen boundary. The following fire explosion, outward fragments and expanding distortion wave remain visible before the menu appears. Black event horizons mask every fragment and fire pixel inside the core. Black-hole engine burn increases strongly with proximity; player engines stay blue. The whole exhaust stream curves toward the attracting hole and narrows into the first horizon it reaches. Its bounded path ends at the near rim, even across rotating/scaling ships or overlapping wells, so no flame shines out the far side. Escaping smoothly restores ordinary exhaust. Lighting remains consistent within each sector and changes gradually between sectors.

See the [code guide](../docs/CODE_GUIDE.md) for ownership, tuning and test commands, the [fighter assets](assets/ships/README.md) for sprites and prompts, and the [gravity assets](assets/effects/README.md) for accretion textures. Artifacts in `build/` are generated and ignored by Git.

The right-side circular glass buttons use icons and small inventory counters. An existing steering drag always retains ownership when crossing them. While gravity is armed, new lower-half touches also steer and only upper-half taps select a target. Each successful button action emits one short, weapon-specific haptic; unavailable clicks do not claim a successful launch, and the vibration toggle mutes every pulse. The top information bar and gravity instructions are removed. The current score and three life hearts float beside one another, with the saved record underneath. Once the current score beats the record from the start of the run, only the live score remains, highlighted in mint. Equality still shows both; each new run restores the saved target. Pause remains at the upper right.

Multiple gravity fields pause their lifetimes until interaction resolves: black cores join through a liquid neck and overlapping lobes before merging, mixed cores annihilate safely, and white centers repel while expanding pressure fronts meet and discharge. Enemy hole size increases gradually with difficulty, with a safe cap. Matter shots use the original smooth additive gravity curves with three times the former pull and push; there is no forced inward-orbit lock. Black horizons absorb on contact. White holes bend shots along smooth curves outside their white core. Lasers form one continuous beam: black horizons absorb it, with strong bending on glancing passes, and white fields curve it outside the core. There are no split laser branches.

Stationary stars render behind the nebulae. All background layers share the same optical distortion, including the distant stars. Nearby solar wind forms smooth translucent clouds, with brightness reduced to 10% of the earlier particles and intensity varying by sector. Planets, moons and gas have subtle tidal effects. The shield combines a bright blue hex grid, shifting color and electrical flow with exaggerated transparent distortion, sized to fit every upgraded hull. Its diffuse haze is reduced to 10% of its previous brightness so the shell remains readable without obscuring the ship.

Lake-like ripples cover the complete screen: white-hole waves expand, black-hole waves converge, and distortion falls off with distance. Each field’s wave speed is exactly three times the unresisted ship speed it would cause at the player’s position, including distance weighting and acceleration. Shield immunity and taps do not freeze the waves; pausing the game does. The existing near-core distortion and accretion artwork remain.

Asteroids use six detailed 2D ore sprites based on the supplied ice, ash, magma and fractured-world references. All sizes can use each material; fragments inherit it. Fine texture, baked depth and subtle shader reflections replace the old polygon plates. Collision radii, durability and breakup rewards stay the same. See [asteroid artwork notes](assets/asteroids/README.md).

The near background now includes twelve painted cosmic formations: fractured worlds, debris rivers, accretion disks, galaxies, nebula filaments and supernova remnants. A shuffled sequence uses every formation before reusing one, with a fresh journey on each app launch and varied placement, scale and tint. Three reusable surfaces travel at 12 logical pixels per second, behind the planets (22) and ahead of clouds (5) and distant stars. At least one full viewport height of empty space separates their rotated bounds, without changing planet spacing. All layers share the sky's gravity refraction. About 30% of distant stars gently twinkle on independent 2–6-second cycles. Planet rings use translucent dust, ice grains, irregular density and globe shadows instead of line strokes. See [background artwork notes](assets/backgrounds/README.md).

Boss destruction fractures the original supplied painting into irregular armor pieces. A single cached GPU mesh moves and rotates every piece and spark continuously, spiraling black-boss debris inward and bursting white/asteroid debris outward; there is no sprite-frame sequence or pose crossfade. Energy waves and the final fade use the same continuous render clock. Timing remains 0.65 seconds to open a gravity field and 1.45 seconds for the destruction presentation; pause freezes both. The source hull stops drawing after its 0.15-second fade. Rendering has no fixed FPS cap and permits iOS high refresh rates; the display, operating system and device performance determine the actual rate. Destruction and accretion shaders warm up in a tiny undisplayed viewport during startup to avoid first-use compilation during combat.

All three bosses expose growing armor breaches, scorched plating, and heated edges as their health falls. Their cores animate while the fight runs and freeze on pause. After the asteroid forge's hull breaks, a textured basalt-and-metal reactor with flowing molten energy remains at the forge's existing tractor origin, replacing the old indicator-like core.

Space Warp opens with the supplied Mattit Studio mark and uses a new app icon based on the current player fighter. The application identifiers and existing record location stay stable through the rename. See [branding source and icon prompt](assets/branding/README.md).

## Home, training, and missions

The runtime Mattit Studio logo holds for three seconds on black and fades into
the existing ship scene. Home has tap-to-start, Levels, and Settings, with the
text-only tribute “developed with Godot Engine” along the bottom. Settings
contains separate practical Tutorial and written How to Play. Appearance cycles
through System, Light, and Dark, changing menu and gameplay control colors.

Menu buttons send live distortion ripples outward into the surrounding scene.
The waves stay outside the button face; gameplay buttons retain their existing
animation behavior. Pause presents Settings and Home icons and the hint
“Tap anywhere to continue”; tapping elsewhere resumes the run. Leaving home for a menu blurs the scene, and
launching either flight mode smoothly clears the blur while the existing ship
moves into its playing position. After a loss, blur waits for the ship's final
distortion pulse and any remaining gravity collapse, exit, or shockwave visuals,
then eases in quickly. Boss-mission completion also waits for residual visuals.

Fresh saves choose Easy, Normal, Hard, or Extreme, then enter training automatically; Skip persists and training can always
be replayed. Lessons begin with hold/drag/shoot, then deliberately letting a scout
escape to demonstrate the missed interception rewards. Each instruction card has a
looping demonstration and an explicit Tap to practice button; the card hides
during practice and the relevant control is highlighted. Lessons and mission
completion wait for active effects to finish, then allow a three-second cushion.
During each tutorial cushion, a short “What happened” card explains the action
and its consequence. It fades away before the next instruction; pause also
pauses its reading time. Failed attempts show retry feedback instead of success.
The following 1.8-second handoff keeps the existing flight scene. Completing
training offers Infinite run, Levels, Try tutorial again, and Back to Home.

The opening chapter has nine authored objective missions and its first boss at level ten.
Formations repeat predictably on retries, with optional technique goals and clean-run
medals saved per difficulty. This is a ten-level review batch; see
`../docs/LEVELS-AND-FUTURE-ENCOUNTERS.md` before extending it. Shared difficulty
can be split between levels and infinite runs; returning modes offer their previous
choice if it differs. Mission progress is saved separately from endless scores. Resupply choices are
UI previews only: no ad SDK, billing, payment, or reward is connected.

Android packaging: Godot's template substitutes the game icon for its native
splash. After export, run `tools/blank_android_launch.py` from the repository
root with the exported APK and a separate unsigned output; zipalign and sign
that output with the same development key. This preserves a blank system
launch before the single in-game studio presentation.

iOS packaging uses `tools/ios_launch_screen.py` to install matching Mattit Studio
artwork on opaque black in both `MattitStudioLaunchV3.storyboardc` (system launch)
and `Launch Screen.storyboardc` (the engine's native setup cover). Keeping that
cover present prevents the transparent initial game view from exposing SwiftUI's
white backing. The native artwork is rendered with the same texture, shader,
center, and width scale as the runtime splash, so startup is one continuous
studio presentation. The helper validates source hashes and all compiled NIB
edits, and removes the older image-only `UILaunchScreen` configuration.

The Android launcher uses the light app icon. `tools/ios_app_icons.py` compiles
and validates an appearance-aware native iOS AppIcon catalog with distinct light
and dark artwork. It requires an installed Apple simulator runtime and fails
visibly when that toolchain component is missing. The required Apple runtime is now installed; delivery builds compile both
native appearances into the primary AppIcon catalog. The
in-game Appearance setting changes controls, not the launcher icon.

The player fighter is a closed 3D mesh with the original top artwork, raised
fuselage and engines, side walls, and an underside. An orthographic viewport
composites it into the existing 2D game. Dodge rolls turn this mesh while steering,
weapon collisions, and the vulnerable core remain authoritative in 2D. The final
GPU pose is retained for death fragmentation without synchronous readback.

Boss armor opens by shedding textured fragments, with repeating electrical sparks
at exposed damage sites. The asteroid core remnant ends in a finite explosion.
Black-hole capture time accounts for the ship’s initial distance and unresisted
approach; resistance does not extend this finite lifetime. Haptics stop on pause,
backgrounding, mute, and exit from the affected event. The iOS native host also
links `tools/ios/SpaceWarpHaptics.m` to cancel active Core Haptics players when the
game sends a zero-duration cancellation request.

Regression entry points: `tests/home_overhaul.gd`, `tests/tutorial_actions.gd`,
`tests/input_flow.gd`, `tests/polish_flow.gd`, `tests/ship_near_miss.gd`, and
`tests/ship_dodge_integration.gd`. GPU fixtures include
`tests/polish_visual_probe.tscn` and `tests/boss_visual_damage.gd`.
`tools/test_ios_launch_screen.py` checks the native launch archive patch.
Existing combat and weapon-button suites cover shared controls and paused
resupply behavior.

The electron strike sweeps its finite chain almost instantly with a shared distance
budget and bounded work per frame. Forty-five visible targets clear within 100 ms
in the 30/60/120 Hz timing fixtures; black-hole absorption still stops the chain.
Its spark aftermath remains visible. The laser again uses its original white/cyan
core and broad blue glow, following the current gravity and reflection geometry.
Boss breaches have recessed, shaded armor walls and perspective-projected tumbling
fragments. Settings groups use spacing, and dark-mode glass has a stronger blue tint.

Boss hits no longer flash the entire hull; progressive armor damage, detached
pieces and exposed electrical sparks communicate damage.

Extreme Easy uses Easy combat tuning and is the only mode with contextual hints
while flying. Advice uses current threats and available equipment, fades after
5.5 seconds, and leaves at least 18 seconds between messages; each situational
hint appears at most once per run. Normal retries do not repeat the opening tip.
Hints ignore touch input and hide during pauses, tutorials, death and menus.
All difficulties show brief reminders in quiet three-second boss recoveries and
mission-completion cushions; mission briefings include relevant cannon advice.
Tutorial cushions retain their lesson-specific explanations.

The complete player-ammunition palette is blue, including cannon bodies, engine
trails, laser core/glow, electron filaments and impact sparks. The permanent plasma
upgrade uses a saturated royal blue, clearly distinct from ordinary pale-blue
triple shots. Enemy projectile colors remain distinct.


### October 12 combat follow-up

The first squiggly three-filament laser is restored in blue. Extreme Easy hints highlight the recommended weapon; other modes have no active-flight hints. Electron contact immediately stuns its finite target list, then detonates each target after 0.5 seconds of gameplay time. Pausing freezes that delay.

Full projected hull contact with a black horizon records a loss immediately, independently of the ordinary core hitbox. Hull debris is consumed before the final inward-spiraling explosion flames. Black fields opening at least half a screen from the ship receive three additional seconds once; nearby fields keep their prior timer. Gravity-fight point-defence sparks redirect approaching asteroids without spending ammunition.

Endless flight mixes random solo groups with single-file side-entry formations. Nine routes draw on the supplied references: gentle/tight/wide waves, double waves, S-curves, figure-eights, spiral-inspired coils, corkscrews and smooth snap-back returns. A shuffled deck varies the routes before repeating. Some circuits feint toward the ship before turning away. Each alien follows the leader’s sampled trail at a fixed distance; gaps close gradually, compatible groups merge, and nearby solo aliens can join. Surviving formations complete about three circuits, spark 2.8 seconds before their committed fishing dive, then descend through the bottom. Bottom exits count as escapes. Solo scouts signal those exits based on flight time, independently of player proximity. Stationary sentries never signal an escape. Level eight also uses a curved single-file layout while preserving its gravity objective.

Android audio crash: the recorded fault reads PCM frame 352800 from a 352800-frame flight loop. Loop endpoints now address the last valid frame for all three synthesized loops. Native mixer boundary regressions cover each loop and gravity pitch. Physical Android retest is pending device availability.

Hard and Extreme boss fights keep receiving ordinary small-alien reinforcements during firefight windows, capped at four/six live non-guards respectively. The new arrivals never restore the boss guard shield. No reinforcements spawn during gravity control or after the boss dies.


### Spherical bosses and 3D small aliens

All three bosses now use closed spherical 3D bodies, curved front/back armor and pose-dependent lighting within their existing combat footprint. Damage exposes recessed surfaces, with sparks and debris projected from the curved hull. Collapse fragments sample the frozen live model viewport, avoiding a flat-art switch or GPU readback. The surviving forge reactor is also spherical and its final explosion preserves the current 3D pose. Boss meshes and shaders warm during startup.

Small aliens use closed raised hulls, bank through turns, and retain their graphite/purple artwork. Fourteen live enemies share one 768×768 render target (192px tiles) and one cached mesh. Cannon and exhaust anchors follow the 3D pose; 2D movement, collision rules, formations and shooting schedules remain unchanged. Pause and electron stun freeze model animation.


### Flight-plane fog and resistance taps

Local fog travels at 135 logical pixels per second during flight, with slower Home drift and an eased launch acceleration. One half-resolution field feeds two transparent surfaces around the ship plane. The hull parts the clouds and exhaust leaves up to twelve advected wake samples; formations vary cosmetic altitude above and below the fog without changing collision rules. Pause and tutorial instruction holds freeze the field. Reset clears turbulence while retaining cloud travel for seamless transitions.

Each accepted resistance press launches one independent outward ripple from the ship’s position at that instant. Releasing or holding the finger does not remove or repeat it. Faster presses naturally form a denser train of fronts. Sixteen bounded fronts share the sky refraction pass and fade after 1.15 seconds; their pool is independent of gravity lenses. Collected shields keep their existing appearance and protection.

### Build 14: comets and the second review batch

Comets share ore motion, shield reflection, laser pushing and gravity absorption. Large nuclei split into two medium and then four small pieces; every broken piece explodes. A blast kills nearby aliens, removes one unprotected player life, and deals 18 HP to an exposed ordinary boss. Whole absorption produces no explosion. Electron annihilation detonates the original nucleus after its existing stun delay. The blast radius is 70 + 1.5 × nucleus radius. A shared 40-slot admission budget covers live nuclei and pending blasts, with at most four blast collision resolutions per physics tick and 24 visuals. Families cannot self-chain; new fragments stay readable.

The icy 3D Comet Forge has a permanent shield and 1.5 × ordinary boss durability. It continually launches nuclei through the shield. Shoot while a nucleus center is inside and its outer rim is exposed to damage the boss. Each family can deal 18 HP once. Ordinary weapons cannot damage the hull; laser remains useful for positioning comets. The final hull uses the continuous 3D destruction path and cyan energy.

Twenty levels are authored in two selectable pages of ten. Only 10 and 20 are boss milestones. Existing completed-level-10 saves unlock level 11. Surviving a failed objective receives the same loss quip and early-loss difficulty prompt as a lethal failure; streaks persist. Written How to play now covers formations, warnings, fog, difficulty, ammunition and comet rules. New level solutions and completion cushions have deterministic tests; difficulty and enjoyment still need the creator's playtest.

Android native packaging now lives in `../tools/package_android.py`. It cancels hardware vibration on zero-duration requests, supplies day/night icons and uses Mattit Studio on black. Launcher-specific behavior and physical haptics require an Android device check. Live ads and purchases remain intentionally disabled.

### Build 16: distinct worlds, fleet and faithful fractures

Thirty authored planets combine fifteen surface algorithms with individual palettes, geographic features, atmospheric profiles, zero to three moons, and five smooth annulus profiles. The existing planet speed and screen-gap cadence are retained. Ring edges use derivative-filtered coverage; translucent dust and dense satin bands are verified in actual GPU frames.

Asteroids use seeded convex silhouettes and faceted mineral surfaces. Each breakup partitions its actual polygon and retains material coordinates and scale through both generations. Bullets, ship contact and laser reflection use the displayed outline and actual face normals. Comets retain irregular translucent ice, crystalline cut faces, vapor and water beads on all descendants; their health and damaging blast rules are unchanged.

The small fleet now cycles through Specter, Rapier, Manta, Scarab and Tern: five different closed 3D hulls with distinct wings, bodies and gun/exhaust attachments, sharing one bounded atlas. Normal and plasma triple guns fire parallel at their original speed and damage.

Endless flight and boss milestones continue receiving bounded aliens and ore during black-hole events, including side entrances. Boss and detached black fields bend and shrink incoming bodies into the horizon; whole absorption gives no fragment rewards or comet explosion. Player wells retain their existing motion/return rules. Tutorials and finite mechanic puzzles retain their authored target schedules. Pause freezes traffic.

Focused checks include `tests/rock_materials.gd`, `tests/planet_catalog.gd`, `tests/alien_variants.gd`, `tests/black_hole_traffic.gd` and `tests/world_update_capture.gd`. The frozen build is in `../build/nov28-update/`; current install instructions and remaining work are in the root documentation.

### Build 17: continuous shield motion

Shield steering now runs before movement. Bullets and glancing rocks turn with a bounded angular velocity; centered rocks and comets use a 0.72-second cosine brake and return along the incoming line. The field never teleports an actor or replaces its direction at contact. The current momentum is released when the shield expires or moves away; pausing freezes the catch. A small shield ripple accompanies steering. Doom-shot absorption, comet damage, and actual returned-rock kill credit are retained.

The bank-shot and twin-mirror missions use stationary broad faces oriented from their actual polygon normals to their sentries, preserving readable solutions across phone aspect ratios and safe areas. Laser collision uses per-beam spatial bins to reduce candidate checks while keeping visible-face reflection. The build 17 artifact is archived in `../build/nov29-update/`.

### Build 18: endless flight and Leviathan

Levels are removed from the player-facing game. Home has the infinite-flight prompt and one centered Settings button. Tutorial completion offers infinite flight, practice again and Home; there are no campaign briefings/results or split mode-difficulty controls. Archived unlocks and medals remain saved. A legacy split-difficulty record migrates its infinite-flight choice to the single current setting.

Small aliens again show their five hull-specific exhausts while fighting gravity, with nozzle attachment, pause and electron-stun behavior retained.

Leviathan is a new closed 3D capital carrier with a much broader, deeper hull than the ordinary bosses. It appears after every five ordinary victories: 5, 10, 15, and onward. Its reactors open left → right → center. Each destroyed reactor triggers a brief overload before the next one opens. The active glowing reactor is the shared aim and damage target for bullets, homing cannons, lasers, electron strikes and area effects. Telegraphs mark the alternating column barrages and their safe lane. Capital victories have their own counter and reward; they preserve the ordinary difficulty counter and pending ordinary boss deck.

Relevant checks include `tests/capital_cadence.gd`, `tests/colossus_model.gd`, `tests/home_overhaul.gd`, `tests/difficulty_profiles.gd` and the practical tutorial regressions. Build 18 artifacts and final delivery receipts belong in `../build/dec03-update/`. Native verification, installation and physical gameplay status must be read from those receipts; the earlier 6.5/10 review predates this design and is not a rating of build 18.
