# Performance and Optimization

Course requirement (brief §15): at least 3 performance considerations and at least 2 optimization actions.

## Considerations

| Area | Why it matters for Pistol Stargate |
|---|---|
| Textures / materials | Every model ships 4K PBR maps, but the isometric camera shows most objects at a few dozen pixels. |
| Active GameObjects / projectiles | A bullet hell puts hundreds of bullets and enemies on screen at once. |
| AI update frequency | Swarms of enemies each running pathfinding every frame will cost more than rendering. |
| Polygon count | Store-bought weapon models range up to 339k triangles, but a gun is ~40 px long on screen, and several lie on the floor at once. |
| Dynamic lights and shadows | With no sun, every lamp is a real-time light; each shadowed lamp renders the scene again into its shadow map, and an omni light needs six views. |

## Optimization actions

| # | Action | Before | After | Date |
|---|---|---|---|---|
| O1 | Downscaled oversized texture maps before import (Laugo Alien Pistol 4K → 1K, Portal Frame 4K → 2K)  | ~100 MB of source PNGs for the gun and portal | ~22 MB | 2026-11-02 |
| O1b | Same downscale for the 12 new weapons, chicken and boss (all maps to 1K, JPG where no alpha is needed) | ~880 MB of source textures | ~25 MB in the project | 2026-11-02 |
| O2 | Decimated the heaviest weapon models in Blender before import (Ares LMG, PX rifle, Capper, plasma gun) | 339k / 130k / 31k / 29k triangles | 27k / 16k / 12k / 15k | 2026-11-02 |
| O3 | Bullets are plain nodes that ray-cast each frame (no physics bodies) and share one cached material per colour, so hundreds of bullets don't create hundreds of materials | one material + one physics area per bullet (first version) | one ray query per bullet per frame; ~1 material per gun colour | 2026-11-02 |
| O4 | Fewer, far-reaching shadowed lamps instead of many small ones; small glows (trims, crystals, slot machines, grapple points) have no shadows; the lamp models never shadow their own light | First no-sun version: hub 20 shadowed lights (13 lantern posts, 4 chandeliers, 3 table lamps), Proving Grounds 16 (16 lantern posts; its 8 wall lanterns had no shadows) | Hub 15 (6 posts, 2 wall lanterns, 4 chandeliers, 3 table lamps), Proving Grounds 12 (9 posts, 3 wall lanterns). Measured at 1920x1080, vsync off, RTX 3050 Ti laptop GPU: hub 154-203 fps (4.3-5.8 ms GPU), Proving Grounds 204-254 fps (3.3-4.3 ms GPU). The first version was not timed, so there is no before figure | 2026-12-11 |
| O5 | Blood and oil splatters are capped at 120 decals: the oldest is removed when a new one lands, and splatters freed with an old level are dropped from the list | Every kill left decals for good; a long Arena run kept piling them up | At most 120 decals alive at once, whatever the kill count | 2026-12-12 |
| O6 | Lights and cameras embedded in enemy model files are removed when an enemy spawns (the drone model shipped two directional lights) | Each drone added two extra directional lights to the scene: 5 drones in the High Rollers' Floor meant 10 extra directional lights, and the casino washed out | No extra lights from enemies | 2026-12-12 |
