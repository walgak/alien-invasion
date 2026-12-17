# Final boss artwork

The three 1254 × 1254 transparent PNGs were created with the built-in image-generation tool from the player's supplied boss concept sheets. Labels and illustrated attack examples on those sheets are visual references, not new game instructions. The later white/blue white-hole sheet is the primary white-hole design.

- `black-hole.png`: graphite/silver jagged armor, floating violet scythes, black singularity.
- `white-hole.png`: ivory/silver segmented armor, blue conduits, gold seams, white reactor.
- `asteroid-forge.png`: basalt boulder armor over orange-lit mechanical couplings.

The full generation prompts are in [generation-prompts.md](generation-prompts.md). Original generated alpha is preserved. Mipmaps keep the fine details clean at phone resolution.

`boss_artwork.gd` renders each hull at 272 logical pixels, roughly three times the base player's 88-pixel artwork. `boss_model.gd` builds closed, rounded 3D armor that follows the original transparent silhouette and preserves the gaps between its arms. The original textures retain their metal, rock, and colored lighting; explicit game time animates the central reactors and conduits. Health opens recessed breaches, ejects matching armor pieces, and adds recurring electrical sparks and smoke. Hits do not flash the whole hull.

Destruction retains the last rendered 3D pose and its damage. A shared fracture mesh moves continuously while luminous channels from the supplied destruction sheets blend and flow between stages. The purple implosion, blue burst, and amber breakup keep their distinct appearances without stepping through eight held poses. All motion freezes when paused.

`boss.gd` centralizes damage, shield, guard-orbit and dodge radii. The entire Boss node must never be scaled: its traveling cannon and active hole coordinates are already in arena space. Attack timing, health progression and launched-hole physics are unchanged. The alien-throwing carrier was removed from the roster; ordinary alien swarms and boss guards remain.
