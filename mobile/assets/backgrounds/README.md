# Cosmic scenery

Two original RGBA sprite atlases were generated with the built-in image-generation tool on 3 October 2026, guided by the user's supplied cosmic-art references. The reference JPGs are not bundled in the game. Each 1024×1536 atlas has two columns and three rows; generated alpha is preserved without offline pixel edits.

Atlas A, row-major: fractured blue moon, amber accretion disk, violet shattered world, icy debris stream, teal/violet filaments, orange supernova remnant.

Atlas B, row-major: ringed cyan giant, cosmic aurora, volcanic crescent, spiral galaxy, red cloud vortex, twin moons with an icy debris bridge.

Generation specifications: independent detailed cinematic space-art cutouts on transparent backgrounds; no text, labels, ships or UI; each scene stays within a square cell with clear margins and fading glows. Rocky opaque bodies retain their dark surfaces. Fine dust, turbulent gas, soft lighting and depth replace outlined geometric decoration.

`cosmic_scenery.gd` uses three reusable surfaces. Twelve shuffled features appear once per deck; deck boundaries cannot repeat a feature. Each app launch starts a new seeded journey. Position, scale, tilt, tint and brightness vary between appearances, while absolute visual time makes pause and resume stable. Scenery scrolls at 12 logical pixels per second: slower than planets (22) and faster than distant clouds (5) and stars. Successive scenery pieces leave at least one full viewport of empty vertical space between their conservative rotated bounds, independent of random scale, atlas aspect or viewport shape; planet spacing is unchanged. They share gravity refraction and planets occlude them. These are scenery, with no collision or gameplay force.

Original generated files:

- Atlas A: `exec-de5ec9c8-f16e-420f-ba67-38652f4093a6.png`
- Atlas B: `exec-1bf8d5fc-9206-493b-99e4-45f1c52976ab.png`

## Remastered ocean world

`nasa-blue-marble-2048.png` is the original 2048×1024 Blue Marble mosaic from
[NASA Scientific Visualization Studio, item2915](https://svs.gsfc.nasa.gov/2915/).
[Original asset](https://svs.gsfc.nasa.gov/vis/a000000/a002900/a002915/bluemarble-2048.png).
Credit: NASA/Goddard Space Flight Center Scientific Visualization Studio.
The Blue Marble Next Generation data is courtesy of Reto Stockli (NASA/GSFC)
and NASA's Earth Observatory.

The image is used as spherical albedo, with real-time game lighting and a restrained
colour grade in the shader; the source pixels are unmodified. NASA media is used
under its [Images and Media Usage Guidelines](https://www.nasa.gov/nasa-brand-center/images-and-media/).
No NASA identifier or implication of endorsement is included.
