# Asteroid artwork

`ore-atlas.png` is the original generated 1536×1024 atlas, arranged in six 512×512 cells: cyan ice, ash crystals, magma, fractured olive rock, scorched blue rock, and a second ash boulder. It was made with the built-in image-generation tool from the user's five asteroid references. The generation brief and final background-preparation prompt are in `ore-atlas.prompt.txt`.

`asteroid_ore.gdshader` samples mineral detail from inside each atlas tile. The green production background and old rounded edge are outside that sample area. A seeded mesh in `rock_geometry.gd` supplies the outline, relief faces, and an antialiased edge. Shared upper-left lighting gives matte rock and clear ice related materials.

A split partitions the actual outline and retains the parent's texture coordinates. Both pieces begin in their original positions, reveal their cut faces, then ease into their separating motion. They retain the parent's material scale permanently, so even settled second-generation fragments can reconstruct the whole using only rigid placement. Collision and laser normals follow the visible polygon. Nominal radii still determine durability, split classes, blast radii and rewards.

Comets use a pale ice material, exposed crystalline cuts, and a soft vapor wake with drifting water beads. Their fragments retain the ice and wake at the smaller size.
