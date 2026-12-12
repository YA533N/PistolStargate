# MCP / AI-Assisted Development Journal

Course requirement (brief §13): at least 4 documented AI-assisted tasks spread across development.
Copy the template for each new task. The sections marked *(team)* must be written by us, not the AI.

---

## Task 1: Project setup and foundation

- **Date:** 2026-11-02
- **Type:** Project understanding + script development
- **Tool:** Claude Code (AI coding assistant in VS Code)
- **Team member:** Mohamed Ashraf

**Task description**
Set up the Godot 4.7 project for Pistol Stargate from the GDD: folder structure, input map,
isometric camera, a player movement foundation, basic UI screens and repo housekeeping.

**Prompt / instruction used**
Gave the assistant the GDD (v0.1) and the course brief, and asked it to set up the Godot project
for the empty GitHub repo.

**Relevant output**
- `project.godot` with an input map for every action in GDD §13.1 and named physics layers.
- Folder structure following the course's suggested layout (§12).
- Player controller: camera-relative movement, jump, a 2-grid-unit dash in any direction (on ground or in air), mouse aim.
- Reusable `Health` component, `GameState` autoload (two currencies), `Portal`, isometric `CameraRig`.
- Main menu, HUD, pause menu, and a greybox hub with a jump/dash course.
- Headless smoke test checking camera angle, camera-relative movement and dash distance.

**Errors or incorrect suggestions**
- The first dash implementation ended the dash *before* `move_and_slide()` on its last frame, so every
  dash fell slightly short of 2 grid units. It was caught while writing the smoke test and fixed by
  ending the dash after the move.
- The smoke test first read the camera from the viewport, but headless mode has no current camera.
  This was a problem in the test only, not in the game.

**Testing performed**
Headless Godot run: the camera is pitched 35.26° on a 45° diagonal, W moves the player up-screen,
the dash covers 4.00 m (2 grid units × 2 m), and the dash charge comes back after the cooldown.
*(team)* Playtest in the editor and record the results in `docs/TESTING.md`.

**Student modifications** *(team)*

**Final implementation** *(team, after review)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 2: Hub textures, NPC and dialogue system

- **Date:** 2026-11-02
- **Type:** Script development + debugging
- **Tool:** Claude Code (AI coding assistant in VS Code)
- **Team member:** Mohamed Ashraf

**Task description**
Put the Metal044A texture on the hub walls, add the Alien Orange Trooper model as an NPC, and add
talking to him with a dialogue box at the bottom of the screen.

**Prompt / instruction used**
"Add in the walls in the hub the texture I added to the folder and also add the alien orange trooper to
the scene and introduce talking to him where it shows a box in the bottom where he talks."

**Relevant output**
- Wall material `metal_044a.tres` (world-space tiling) on all four walls.
- Trooper imported from FBX with its PBR material assigned in the import settings, so a re-import keeps it.
- Reusable `NPC` script (talk range, "[F] Talk" prompt, faces the player, freezes player input while talking).
- Reusable `DialogueBox` UI (bottom panel, speaker name, typewriter text, F to skip/advance/close).

**Errors or incorrect suggestions**
- First wall render came out black (bug B02). Fixed with a reflection-only sky.
- The NPC played the FBX's first animation, which was a T-pose (bug B03). Found by rendering close-ups of each animation.
- The first test run failed with "Could not find type NPC": new `class_name` scripts aren't registered until Godot rescans the project. Fixed by running an import pass first.

**Testing performed**
Automated windowed run that sends real F key events: out of range does nothing; in range shows the
prompt; F opens the box and disables player input; F skips the typing; repeated F steps through all lines
and closes; input is re-enabled; trooper turns to face the player. Screenshots checked for the box layout,
walls and animation.

**Student modifications** *(team)*

**Final implementation** *(team, after review)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 3: Wall fix, platform textures, gun, portal frame, poster

- **Date:** 2026-11-02
- **Type:** Debugging + project organization
- **Tool:** Claude Code (AI coding assistant in VS Code), Blender 5.2 command line
- **Team member:** Mohamed Ashraf

**Task description**
The walls didn't look like the chosen texture. Add the new platform textures, the poster, the gun, and put every
texture in `assets/textures/` so the whole team can find them in Godot. Change the trooper's opening lines.

**Relevant output**
- Root cause for the walls: Metal044A is a near-mirror silver, and the reflection sky added in Task 2 was purple,
  so the walls showed up lavender. The sky is now neutral steel grey, and the walls render silver.
- Metal062C on the steps, Metal049A on the landing pad.
- Gun converted from .blend to .glb with Blender on the command line (auto-run scripts disabled), textures downscaled, 3 materials linked.
- Portal frame imported and textured, not placed yet.
- Poster used as the main-menu title. All textures moved under `assets/textures/<asset>/`.
- Trooper now opens with alien gibberish, then "*BEEP* ...I forgot to turn on my English translator."

**Errors or incorrect suggestions**
- The Task 2 wall fix (purple sky) was incomplete: it removed the black but hid the texture's real colour. That's why the team flagged it.

**Testing performed**
Rendered the main menu, the full hub, close-ups of the walls, steps and gun, and the first dialogue line. Checked the import settings link every model material.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 4: Pistol in hand, shooting, portal frame, NPC idle

- **Date:** 2026-11-02
- **Type:** Script development + debugging
- **Tool:** Claude Code (AI coding assistant in VS Code)
- **Team member:** Mohamed Ashraf

**Task description**
Put the Laugo Alien Pistol in the player's hand and make it shoot; replace the placeholder portal ring
with the portal frame model; stop the Orange Trooper animating until he's talked to.

**Relevant output**
- Reusable `Weapon` (fire rate 6/s, damage 10, bullet speed 30 m/s, Muzzle marker) and `Projectile` (ray-cast bullets that damage any `Health`).
- Pistol scene in the player's hand; hold left mouse to fire toward the cursor; disabled during dialogue.
- NPC option `animate_only_while_talking`: holds the first frame of the animation, plays during dialogue.
- Portal frame placed in the hub's ArenaPortal, keeping the existing trigger.

**Errors or incorrect suggestions**
- First bullet version used `Area3D`, which doesn't detect walls under Jolt physics (bug B04).
- The portal's emission setup made it pure white (bug B05).
- Several test-script mistakes along the way: moving the mouse in window coordinates instead of viewport coordinates, and counting render frames instead of physics frames. None of these were in the game itself.

**Testing performed**
Windowed tests: trooper still at start, animating while talking, still after; held fire on a dummy with
`Health` = 3 hits / 30 damage in 0.5 s; bullets removed on wall impact; screenshots of the gun in hand and the portal.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 5: Weapons, rarity loot, Infinite Pistol, Proving Grounds tutorial and boss

- **Date:** 2026-11-02
- **Type:** Script development + asset pipeline + debugging + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Blender 5.2 command line, Python (Pillow)
- **Team member:** Mohamed Ashraf

**Task description**
Import the 12 weapons from the `weapons` folder with varying rarity; weapons on the floor shine a beam in their
rarity colour; an item card with the weapon's silhouette, rarity rank and what it does; a cheat to spawn/equip
any weapon to test it. The existing pistol becomes the Infinite Pistol: it one-shots normal enemies, which then
drop 2-3 weapons, ammo and cash, and it only recharges after kills. New start: no weapon; the Orange Trooper
teleports the player to a tutorial area, hands over the pistol, makes them shoot a chicken ("you have to be
merciless... do you understand?"), then THE FIRST DESCENDANT boss with a machine gun, in a big arena with
hide-spike traps and obstacles to jump.

**Prompt / instruction used**
The team's full feature description (weapons first, then the tutorial flow, then the arena hazards).

**Relevant output**
- Asset pipeline: Blender CLI script that bakes each gun (FBX/OBJ/glTF/.blend, some rigged) into one static mesh,
  turns the barrel to -Z, scales it to a hand-held length, decimates the heavy ones and exports a texture-less GLB;
  Python script that downscales every texture to 1K into `assets/textures/<gun>/` and writes one material per slot.
- `WeaponData` resource per gun (`resources/weapons/`), `WeaponLibrary`, `Rarity` (5 tiers + Infinite).
  Specials: poison, homing, explosions, pierce, ricochet, railgun beam, chain lightning, spin-up, shotgun spread.
- `Arsenal` on the player: 2 slots + the Infinite Pistol, ammo, Q/wheel/1-2-3 swapping, F pickup/swap,
  pistol kill-charge and miss refund, saved in `GameState` between scenes.
- `WeaponPickup` (rarity beam + ring shaders, spinning model), `LootPickup` (ammo/cash/health), `Loot` (drops,
  jackpot), HUD `WeaponCard` (silhouette rendered in a SubViewport) and `WeaponPanel`, boss health bar.
- `Enemy` base, `Chicken` (code-animated), `FirstDescendant` boss (sweep and burst attacks with wind-up),
  `TrainingDummy`, `SpikeTrap`, dialogue questions with answer buttons, `Transition` fades, F4 cheat menu.
- `proving_grounds.tscn` with the scripted tutorial and a boss checkpoint.

**Errors or incorrect suggestions**
- Five guns rendered pure white: the material generator repeated bug B05 (emission operator Add). See B07.
- The chicken and spike-trap FBX imports silently failed because new FBX files defaulted to the FBX2glTF importer (B08).
- The chicken couldn't be hit: bullets fly at hand height, above its 0.9 m model (B06). Found by the end-to-end test.
- The item card stretched to the bottom of the screen (B09). Found in a screenshot.
- Test-harness mistakes (not game bugs): compiling the test before the autoloads existed; setting the trigger
  flag directly instead of simulating the mouse button; a loop counted render frames instead of physics frames.

**Testing performed**
Two headless suites, both passing with 0 failures:
- Weapons test (30 checks): every gun damages a dummy, poison, spin-up 5 -> 18/s, chain lightning, pistol
  instakill + jackpot + miss refund + 3-kill recharge, pickup focus/swap/drop, ammo refill, spike trap damage,
  loadout saving.
- End-to-end test (21 checks): hub talk -> teleport -> pistol -> "No" re-asks -> chicken -> 3 weapons -> boss lands
  and fires -> boss killed with the dropped guns -> portal opens -> checkpoint restart.

Windowed screenshots were also checked for the beams, item card, HUD, boss, spike traps and cheat menu.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 6: Startup errors and the style meter

- **Date:** 2026-12-11
- **Type:** Debugging + UI/shader development + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Godot 4.7 headless runs, Python (Pillow) to inspect the art
- **Team member:** Mohamed Ashraf

**Task description**
Fix the errors shown when starting the game. Then add an ULTRAKILL-style style meter on the right of the screen
using our Aseprite rank art (Demise, Cutie, Afro, StarGate, SStargate), with a shader and a box around it, bonuses
such as perfect dodge, midair kill, 5 kill streak and switch weapon kill, and the red line under the rank as the time
left before dropping to the rank below. It should feel rewarding ("dopamine inducing").

**Prompt / instruction used**
"there's 6 errors when I start the game, pull the latest commit and let's start working", then the error text
"Cannot call method 'set_input_as_handled' on a null value", then the style meter description above.

**Relevant output**
- B13: guard in the terrain addon's `rebuild_chunks_structure()`. B14: `RowMenu` marks input handled before emitting.
- `scripts/ui/style_meter.gd` (`StyleMeter`, built by the HUD): five ranks with their own points to fill and drain
  speed, a combo multiplier, a bonus feed that stacks repeats, and a debug "rank up" button in the F4 menu.
  Bonuses: KILL, BIG KILL, BOSS DOWN, JACKPOT, OVERKILL, EXPLODED, CHAIN REACTION, POISONED, MIDAIR / GRAPPLE / DASH /
  SLIDE KILL, SWITCH KILL, CLOSE CALL, DOUBLE / TRIPLE / MULTIKILL, N KILL STREAK, PERFECT DODGE.
- Three shaders: `style_rank` (glow from the art's colours, shine sweep, flash, glitch, rainbow at the top rank),
  `style_bar` (timer drain with a pale trail, low-time blink), `style_box` (dark box with cut corners, drifting
  stripes, scanlines, rank-coloured border and glow, red flash when hit).
- Small hooks: `Health.blocked` (a hit soaked up by the dash) and `last_hit_kind` / `last_overkill`,
  `GameState.enemy_damaged`, `Arsenal.switched`.
- Rank-up sparks (CPUParticles2D), camera shake, and short chime/blip sounds generated in code (no audio files).

**Errors or incorrect suggestions**
- The title shader first read `TEXTURE` inside a helper function, which Godot 4.7 doesn't allow (shader compile
  error in the first test run); the texture is now passed in as a parameter.
- The first balance (100 points per rank) let six quick kills reach SStargate; ranks now need 90/140/190/250/300.
- First test version chained all kills inside the multikill window, so TRIPLE KILL read MULTIKILL x5 (test mistake).

**Testing performed**
Headless and windowed runs in the hub (23 checks, 0 failures): art cut into 5 titles and 5 bars; first kill shows
Demise; KILL/OVERKILL/MIDAIR/SWITCH/TRIPLE/5 KILL STREAK lines; one PERFECT DODGE per dash with no damage taken;
a hit resets streak and multiplier and costs style; cheat climbs to SStargate; an empty bar drops one rank;
Demise running out hides the meter and clears the feed. Screenshots checked at each rank, mid-slam and after a drop.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 7: Dissolve deaths and blood-red hurt edges (shaders from godotshaders.com)

- **Date:** 2026-12-11
- **Type:** Shader integration + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Godot 4.7 headless and windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Put two shaders from godotshaders.com in the game: "Enhanced Dissolve (+ragdoll alternative tutorial)" and
"Damage / Hurt: pulsing blood-red screen edge".

**Prompt / instruction used**
The two shader page links with "put those shaders in the game".

**Relevant output**
- Both shaders copied unchanged (both CC0) with a credit header: `shaders/dissolve.gdshader`,
  `shaders/hurt_vignette.gdshader`; dissolve material with a FastNoiseLite noise texture `assets/materials/dissolve.tres`.
- `Effects.dissolve()`: the "ragdoll alternative" from the shader author's demo project: the dead body freezes
  (scripts and animations stop), every mesh gets a private copy of the dissolve material, `t` is tweened 0 -> 1, then
  the body is freed. Used by every enemy death (0.9 s; cyan edges for Infinite Pistol kills) and by the boss after his
  death animation (2 s, orange edges; he used to sink into the floor).
- HUD: the flat red hurt flash is replaced by the blood-red edges: a flash on every hit (stronger for bigger hits,
  fading over 0.6 s as the shader page suggests), and a steady pulse below a third of health that gets stronger and
  faster as health drops.

**Errors or incorrect suggestions**
- First tuning of the low-health pulse (0.35 to 0.7) covered too much of the arena at 10 HP; lowered to 0.3 to 0.6.
- One test threshold was stricter than the intended value (test mistake).

**Testing performed**
Windowed and headless runs in the hub (17 checks, 0 failures): a dead chicken stays, frozen, with the dissolve
material on its meshes, reaches t = 0.5 at 0.45 s and is freed after the dissolve; two deaths have independent t;
a pistol kill burns cyan; a hit flashes the edges and they fade out; at 10 HP they stay on with a faster pulse and
healing clears them; the boss plays his death animation, then dissolves and is freed. Style meter suite re-run
(23 checks, 0 failures); Proving Grounds loads with no errors. Screenshots checked mid-dissolve and while hurt.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 8: Kiyotaka Ayanokoji as the player character (rig and animations)

- **Date:** 2026-12-11
- **Type:** 3D character rigging + procedural animation + gameplay integration + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Blender 5.2 run from scripts, Godot 4.7 headless and windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Make the downloaded Kiyotaka Ayanokoji model (FBX + two textures, no skeleton) the main character: rig it,
animate it, and put it in the game in place of the yellow capsule.

**Prompt / instruction used**
"kiyotaka-ayanokoji (1) this is a model, i want it to be the main charecter i want you to rig it and animate it"

**Relevant output**
- `tools/blender/kiyotaka/rig.py`: imports the FBX, scales him to 1.8 m, joins the 9 meshes (keeping the two
  materials), builds a 28-bone humanoid skeleton from measured body landmarks, and paints skin weights by rule for
  each source mesh (pants follow the hips and legs, the jacket blends up the spine and out along the arms, with
  some thigh weight in the hem so a raised knee doesn't poke through; head, hair and face follow the head).
- `tools/blender/kiyotaka/anim.py`: 11 clips made from code: idle (gun hand forward, left hand in his pocket,
  breathing), run forward/backward/left/right (one shared cycle length so they blend in step), jump, fall, land,
  dash, slide and grapple. The trunk is posed by angles; arms and legs by two-bone IK to target points, so the
  feet plant on the floor and the right hand grips the gun at `Body/Hand` in every frame of every clip. The
  script prints the gun-hand error per clip (0 for all) and renders check images.
- `scripts/player/player_model.gd` + `scenes/player/player_model.tscn`: builds an AnimationTree in code: a 2D
  blend space of idle and the four runs, driven by the velocity in the direction he faces (so strafing and
  backpedalling use the right clip), speed-scaled, under a transition for jump / fall / land / dash / slide /
  grapple chosen from the Player's state.
- `scenes/player/player.tscn`: capsule mesh replaced by the model (collision capsule unchanged); the Hand
  marker moved from 0.45 m to 0.17 m right of centre so the gun sits in his hand instead of out to the side
  (height unchanged at 1.1 m, so bullet height and the low-wall cover from B06/B10 are unaffected).

**Errors or incorrect suggestions**
- The first gun grip left the thumb pointing straight up like a spike; a thumb bone was added and turned to
  lie along the gun.
- The first dash pose made the gun hand leave the gun for a moment during the crossfade (B15).
- A first attempt to explain a one-frame pose spike blamed zero-length frames; testing disproved it. The spike
  was only ever seen in the frame or two after the test read a screenshot back from the GPU, and never in runs
  without screenshots, so the test skips the frames after each screenshot. Not fully explained; if it ever shows
  up in play it would be a single frame after a long stall.

**Testing performed**
In Blender: renders of every clip from four angles, close-ups of shoulders, hips and hands, and per-clip
checks (gun-hand error 0 m for all 11 clips; feet within 2 cm of the floor at the ends of the longest strides).
In Godot: the model imports with 28 bones, 11 looping/one-shot clips and both materials. Automated player test in
the hub (25 checks, 0 failures, headless and 3 windowed runs): model 1.8 m tall facing the aim, legs moving while
running, the run blend matching the velocity, jump -> fall -> land -> idle, dash, slide, grapple, and the right
wrist staying 0.087-0.099 m from the Hand marker in every state (the designed offset is 0.087 m). Every
state-to-state crossfade measured with the player frozen: worst 0.108 m. Style meter (23) and dissolve (17)
suites re-run with 0 failures; Proving Grounds loads with the new player. In-game screenshots checked.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 9: Lighting from visible sources (lanterns, chandeliers, glowing objects)

- **Date:** 2026-12-11
- **Type:** Lighting design + procedural 3D models + shaders + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Blender 5.2 run from scripts, Godot 4.7 headless and windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Stop lighting the levels automatically (sun and bright ambient light): every light should come from something you
can see, such as a lantern, a chandelier or, since the hub is a gambling hub, casino lights. After the first
version, make it less dark with fewer lanterns that each light a much bigger area, and let some objects give off
a little light of their own.

**Prompt / instruction used**
1. "i want the things not autoamtically lighted i wnat either a lantern or a chandalier but isnce its a gambling hub maybe a light source i just dont wnat things to be lighted automatically i want soemthing thats a source of light"
2. "okay use less lanterns but also same principles but some objects emit small light cu this feels too dark make each lantern gets alot of radius of light around them so u get less lanterns"

**Relevant output**
- Both levels: the sun is removed, the sky used for reflections is dark, and the ambient light is a faint
  coloured tint (`ambient_light_energy` 0.14, the one knob for overall brightness).
- `tools/blender/lights/fixtures.py`: builds five models from code: a two-tier gold chandelier with candles and
  crystal drops, a green-shaded pendant lamp, an iron lantern post, a wall lantern and a glowing crystal cluster.
  Each has a scene in `scenes/levels/props/lights/` that puts the light at its glowing part; the lamp models never
  shadow their own light.
- `scripts/levels/light_flicker.gd` (`LightFlicker`): flame flicker, neon drop-outs, slow pulse or colour cycle.
- Hub: 4 chandeliers and 3 table lamps in the casino, colour-cycling slot machine glows, neon sign and screen
  lights, the two pink interior lights moved next to the neon tubes they come from; outside, 6 lantern posts and
  2 wall lanterns (range 17 m with a soft falloff, so one post lights about a 15 m circle) and 6 crystal clusters
  at the feet of the mountains.
- Proving Grounds: 9 lantern posts and 3 wall lanterns (down from 16 and 8 in the first version).
- `scripts/levels/glow_trim.gd` (`GlowTrim`): glowing strips plus a small unshadowed light on a box: a cyan
  outline on the movement-course blocks, a pink seam on the crates, an orange outline on the arena's low walls.
- `shaders/portal_veil.gdshader`: a swirling violet veil inside both portal arches, which gives the portal's
  light a visible source.
- Grapple points got a glowing material and a small pulsing light; every shot now flashes a short light in the
  bullet's colour at the muzzle (`scripts/weapons/weapon.gd`).
- `assets/materials/arena_floor.tres`: a matte version of the arena floor (B16).

**Errors or incorrect suggestions**
- The first version was too dark and used too many small lanterns (16 posts and 8 wall lanterns in the arena);
  reworked after the team's feedback (prompt 2).
- The arena floor went black once the sun was gone, and later showed streaks that looked like light from nowhere
  (B16).
- The portal's light first had nothing glowing to come from (the frame only has two small red eyes), so the veil
  was added.
- The first trim lights sat just above the blocks and made bright hot spots on their tops; they now sit just
  inside the box, under the top face, so only the ground round the block lights up.
- Testing mistakes, not game bugs: the lighting test first seemed to hang, because a type error stopped the test
  script from loading; it also counted every lantern post twice (the post and its model share a name). The older
  suites hung when given a screenshot folder in a headless run, where no frames are drawn.
- A faint idle glow on the spike traps was considered and left out: the traps are meant to be hidden until
  stepped on.

**Testing performed**
Automated lighting test on both levels (47 checks, 0 failures): no sun, faint colour ambient, dark reflection
sky, every level light within 1.5 m of something visibly glowing, at most 10 lantern posts per level, every glow
trim built, each fixture's light next to its glowing part and not shadowed by its own model, the four flicker
modes, and the muzzle light turning on and fading. Screenshots of both levels from fixed camera spots after each
change. Frame rate at 1920x1080, vsync off, RTX 3050 Ti laptop GPU: 154-254 fps (see PERFORMANCE.md, O4).
Style meter (23), dissolve (17) and player (25) suites re-run with 0 failures.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 10: Wallet HUD (poker chips and relics) paid by the style meter

- **Date:** 2026-12-11
- **Type:** UI / HUD + game economy + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), OpenGameArt (CC0 icons), Godot 4.7 headless and windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Replace the plain "Weapon $0 Relic 0" text under the health bar with a proper money display: a poker chip icon
with the weapon money next to it, a suitable icon for relics, and make the style meter the source of money, so
the more style the player has, the more money they earn. After the first version: use real icons instead of the
generated ones, and put the display under the health and dash bar.

**Prompt / instruction used**
1. "okay i want the weapons money in the right i want it to be poker chips logo with the money number next to it and the relics find a suitable relic icon and this is the style meter currency the more you get style how much u get money so fix that UI better"
2. "the icons for momney and poker chips look ai generated try to get it and add it underneath the health bar and dash bar"

**Relevant output**
- `scripts/ui/wallet.gd` (`Wallet`): a small box right under the health and dash bar: the poker chip and the
  chip count, under it the relic icon and the relic count, and the style payout at the bottom. Gains count up,
  bump their icon and slide a "+N" out to the right of the count (in the style rank's colour for style payouts,
  green for cash on the floor, red "-N" when spent; quick gains add up into one "+N"). Large numbers get commas.
- Icons (`assets/textures/ui/wallet/`, both CC0, ASSETS.md #40 and #41): the red-and-white chip from Kenney's
  Boardgame Pack and the cyan eye amulet from the Dungeon Crawl Stone Soup tiles (an ancient-looking charm, to
  fit the Stargate theme).
- `scripts/ui/style_meter.gd`: every style bonus (kills and tricks, not plain hits and not the debug rank-up)
  pays 0.05 chips per style point, times the rank's payout: x1 Demise, x1.5 Cutie, x2 Afro, x3 StarGate,
  x5 SStargate. Fractions carry over to the next bonus. The wallet shows "STYLE PAYOUT x2" in the rank's colour
  while the meter is up (a "STYLE EARNS CHIPS" reminder shown while it was down was removed in Task 11).
- `scripts/systems/game_state.gd`: new `currency_added(weapon, relic, source)` signal so the HUD knows where
  money came from. Cash on the floor still drops and now shows "+N CHIPS".
- The old text line (`CurrencyLabel` in `scenes/ui/hud.tscn`) is removed.

**Errors or incorrect suggestions**
- The first version drew its own 16 x 16 icons from a Python script and put the box at the bottom right, above
  the weapon panel. The team found the icons looked AI-generated (prompt 2), so they were replaced with CC0 art
  from OpenGameArt, the script was deleted (running it again would have overwritten the new icons), and the box
  moved under the vitals. There, a "+N" rising above the count would cover the dash bar, so the two currencies
  are stacked and the "+N" slides out to the right instead.
- The debug rank-up cheat first paid chips too, which inflated the count while testing; it no longer pays.
- How relics are earned was not specified, so it is unchanged (only the F3 cheat gives relics for now).

**Testing performed**
Automated wallet test in the hub (34 checks, 0 failures): the old text is gone, the wallet sits right under the
health/dash bar, lined up with the dash block and no wider than the bar, the chip is drawn smooth and the amulet
pixel-sharp, and the two counts line up; the first kill pays
exactly 3 chips (65 style points x 0.05, fraction 0.25 kept); hits alone pay nothing; quick kills merge their
"+N"; SStargate pays 5x; pickup, relic and spend pops in the right colours; the counts end on the real values;
the caption follows the meter's rank and resets when it fades; floor cash is still collected. Screenshots at
1920x1080 at each step. Style meter suite re-run: 23 checks, 0 failures.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 11: Bottom-right box art, grapple rope and preview line

- **Date:** 2026-12-11
- **Type:** UI / HUD + gameplay feedback + asset sourcing + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), ambientCG (CC0 texture), Godot 4.7 headless and windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Remove the "style earns chips" words from the wallet, use the team's exported `bottom-right-box-UI.png` as the
bottom-right box, and find a grappling hook line so the grapple shows where the rope goes.

**Prompt / instruction used**
"remove the words style earns points , and also i exported bottom-right-box-ui.png i want it to replace th ebottom right box plz and also try to get fetch a grabbling hook line so we can add it to the grabbling hook mechanic so we know where the line goes"

**Relevant output**
- Wallet: the "STYLE EARNS CHIPS" line is gone; the payout line ("STYLE PAYOUT x2") only appears while the style
  meter is up.
- `scripts/ui/weapon_panel.gd`: the panel's background is the team's Aseprite box (found in the Aseprite folder
  and copied to `assets/textures/ui/weapon_panel/`), trimmed, scaled 3x with sharp pixels and stretched as a
  nine-slice so the rounded corners never stretch. All text got black outlines for the red background; an empty
  gun's ammo is amber instead of red. The rarity-coloured border is gone (the art has its own border); the weapon
  name keeps its rarity colour.
- `scripts/player/grapple_rope.gd` (`GrappleRope`, added to the player in code): a textured rope (ambientCG
  Rope 001, CC0) from Kiyotaka's left hand bone to the grapple point. It shoots out in 0.12 s, wobbles, sags when
  slack and snaps back on release. While not grappling, a faint dashed red line points to the grapple point a
  grapple would catch, so you know where the line will go.
- `scripts/player/player.gd`: the "which grapple point" choice is now `grapple_candidate()`, shared by the grapple
  and the preview line; `grapple_target()` and `rope_length()` let the rope read the grapple state.

**Errors or incorrect suggestions**
- The rope was first too thin and dark to see from the game's camera distance; then, with a glow added, it
  looked almost white. Settled on a thicker rope with a very faint glow after comparing screenshots.
- One check in the new test first failed because it looked at the rope before the rope's first update that frame
  (a timing mistake in the test, not a game bug).

**Testing performed**
New grapple/HUD test in the hub (16 checks, 0 failures): the rope starts at the LeftHand bone, the preview line
shows when a point is in range and hides while grappling, the rope's ends are on the hand and the grapple point,
it retracts and disappears after release, the panel uses the box art at 3x with sharp pixels, and the payout line
is hidden until the meter is up. Screenshots at 1920x1080. Wallet (34), style meter (23), dissolve (17) and player
(25) suites re-run with 0 failures.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 12: The hub: bar, relics, wake-up, yard level design and a shooting range

- **Date:** 2026-12-12
- **Type:** Level design + gameplay systems + asset sourcing + art direction + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Poly Haven and ambientCG (CC0 models and textures), Blender 5.2 (scripted), Godot 4.7 headless and windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Turn the starting hub into a proper home base: a bar that sells weapons, relics with perks next to it, NPCs,
playable slot machines, breakable boxes, lanterns and greenery, a wake-up intro at the start of a run, and real
level design outside, in a colourful but gritty, realistic style. Built on top of a teammate's level-design branch.

**Prompt / instruction used**
"add a bar in the casino room get a model from somewhere and make the starting hub really good level design ... make the bar the shop were u can buy weapons ... make some relics as well next to the bar ... that has perks like faster dodge faster reload more ammo ... make an npc, make the first npc u meet stop emoting"; later "let the start of the game be the player waking up", "add details like bushes models lanterns on the wall boxes u can break ... make it play a slot machine", "these relics looks ai generated ... get something else", "theres not much level design and make the art style look colorful yet gritty and realistic", "change the textures if needs be to the floor and walls" and "add the puppet from the cheats to the hub area so when u buy a gun from the bar u can try it".

**Relevant output**
- The bar (`scenes/hub/bar.tscn`, `scripts/hub/bar.gd`): a scripted Blender counter and shelves dressed with
  Poly Haven bottles, goblets, barrels and stools; four guns for chips (`scripts/shop/shop_item.gd`), restocked
  after every level, not on a plain re-entry (`GameState.bar_stock`). Dee the bartender greets you.
- The relic stand (`scenes/hub/relic_shop.tscn`): four relics (`resources/relics/`, `scripts/relics/`) bought with
  relic gems. "Faster reload" became faster fire, because the game has no reload. Owned relics show as sold.
- NPCs from the casino character pack: Dee, Madame Fortuna, Brick the bouncer (talkable, explains the hub) and two
  animated guests (`scripts/hub/patron.gd`). Pickle-yo no longer does his fist-fight loop: he stands with his
  arms down (`pose_bone_rotations` on `NPC`).
- Slot machines: every machine is playable for 5 chips (`scripts/hub/slot_machine.gd`, `scripts/ui/slot_machine_ui.gd`).
- Breakable crates and barrels (`scripts/levels/breakable.gd`): shoot or dash into them for chips.
- Wake-up intro (`scripts/ui/wake_up.gd`, `shaders/wake_up.gdshader`): black screen, eyes opening in blinks.
- Yard level design (generated into `scenes/levels/hub.tscn` by a patch script): realistic CC0 textures
  (asphalt, concrete, brick, rusty corrugated steel) lit by neon, fire barrels and floodlights; a fenced training
  yard round the movement course; a red-carpet walkway between concrete barriers to the arena portal; shipping
  containers (one stack with a grapple point) and a junkyard.
- Shooting range: three training dummies from the cheat menu stand in the training yard. A new `min_health`
  on `Health` makes them unkillable, so they show every hit but drop no loot and never charge the Infinite Pistol.

**Errors or incorrect suggestions**
- The first relic models looked AI-generated; they were replaced with Poly Haven photoscans.
- The first art pass (low-poly palms and bushes, clean shapes, a bright carpet) looked cartoony next to the
  realistic props; it was replaced with photoscanned plants and gritty textures.
- Hand-written spotlight rotations pointed the floodlights the wrong way; replaced by a look-at helper.
- The chain-link fence rendered as solid panels, and the floating labels in the yard vanished (B18, B17).
- The floodlight model was a whole row of lamps that read as tiny tripods; one rig is now cut out in Blender.
- Test harness mistakes: the first range test held the shoot button, which never fires semi-automatic guns, and
  older hub tests didn't skip the new wake-up intro.

**Testing performed**
New hub feature test (25 checks, 0 failures): the wake-up plays once and gives control back, buying a gun with
and without enough chips, the bar stock surviving a hub reload, buying a relic, a slot spin, smashing a crate,
the bartender's greeting and a bought gun hitting a range dummy (run with several different guns). Shooting range
test (11 checks): unkillable under huge hits, instakill and poison, no kill signal, no loot, heals back, and a
cheat-menu dummy still dies. All scripts and scenes load with no errors. Wallet (34), grapple (16), style meter
(23), dissolve (17) and player (25) suites re-run with 0 failures. Screenshots at 1920x1080 of every area.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 13: The Proving Grounds in the hub's style

- **Date:** 2026-12-12
- **Type:** Level art + level dressing + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), ambientCG (CC0 textures), Poly Haven (CC0 props reused from the hub), Godot 4.7 windowed runs
- **Team member:** Mohamed Ashraf

**Task description**
Give the training ground (the Proving Grounds) the same treatment as the hub: realistic, gritty materials lit by
colourful light, and more level design, without changing how the tutorial and boss fight play.

**Prompt / instruction used**
"after u r completely finished with the hub do the same philosophy for training ground"

**Relevant output**
- New concrete materials (`assets/materials/proving_grounds/`): stained floor, formwork walls and shot-up cover
  walls with exposed rebar, replacing the flat red metal floor and the walls' leftover test material.
- Worn floor paint drawn by a script (`tools/textures/pg_decals.py`): the fighting ring round the boss area and
  hazard stripes round every spike trap, so the traps read from a distance.
- A fight-pit setting along the walls the camera sees (north and west): stacked shipping containers, a chain-link
  cage on top of the walls, three floodlights with magenta, cyan and orange spotlights, fire barrels, junk,
  14 breakable crates and barrels, and NO MERCY / FIGHT PIT 7 neon. The south and east sides stay low.
- Environment: SSAO, low crimson fog, a little more ambient light and contrast, as in the hub.
- Applied by a patch script, so the cover walls, traps, grapple points, spawns, ammo and portal stay exactly where they were.

**Errors or incorrect suggestions**
- Two tyres were first placed against a cover wall; the new test caught it and they were moved.
- The first version of the test pressed the wrong key to advance Pickle-yo's lines (a test mistake).

**Testing performed**
New Proving Grounds test (10 checks, 0 failures): no dressing within reach of a trap, ammo cache, lantern, spawn,
the portal or a cover wall; 14 breakables; the boss spawns at the checkpoint, lands, moves 8.7 m and stays in the
pit; beating it marks the level done and opens the portal after Pickle-yo's lines. Screenshots of every side of
the arena at 1920x1080.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 14: Gun sounds, inspecting guns, the boss aiming up, solid props, a better slot machine screen

- **Date:** 2026-12-12
- **Type:** Audio + UI + gameplay fix + level collision + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), OpenGameArt / Kenney (CC0 sounds), ffmpeg and numpy, Godot 4.7
- **Team member:** Mohamed Ashraf

**Task description**
Playtest feedback: the boss couldn't hit a player standing up on the cover walls; guns had no sound; the item card
for a gun on the floor popped up in the middle of fights; the wake-up text should go; the imported props had no
collision; and the slot machine screen looked bad (reels pushed to one side, symbols cut off).

**Prompt / instruction used**
"the boss cant shoot up in the training grounds so make him follow the player even up , add sound effect to every
gun from audio u can find online also, when theres guns in the middle and u go over it the UI of the gun covers the
screen in the middle of the fight ... make it so when u press e it brings up a ui saying the description fo the gun
and whether u equip it or not , also remove the text from when the main charecter wakes up , also add colliders to
the imports u put in the hub and training ground" and "also this does not look very good refine the slot machines"

**Relevant output**
- Boss: his bullets now cruise at 0.5 m above the ground the player last stood on (or chest height while the player
  hangs from the grapple), never below his own floor, so cover still works on the floor.
- Gun sounds: `tools/audio/make_gun_sfx.py` cuts single shots out of real CC0 firearm recordings and layers Kenney
  sci-fi sounds for the energy guns; `WeaponData.fire_sound` / `fire_volume_db`, played by each gun through four
  rotating players with a small random pitch. The boss's gun and explosions have sounds too.
- `WeaponInspect`: E on a gun on the floor pauses the game on its item card; E equips, Q / Esc leaves it. Walking
  over a gun only shows its name and "[E] Inspect".
- The wake-up shows no text.
- `PropCollider`: one box per mesh from the model's bounds on every imported prop in both levels (ferns excepted),
  and a cylinder round the two casino guests.
- Slot machine screen rebuilt: fixed-size reel cells (a tall "7" had pushed the old strip out of line), three-row
  reel window with a payline, round chasing bulbs, an LED strip for the result and a paytable drawn with the symbols.

**Errors or incorrect suggestions**
- The first cuts of the automatic guns' sounds (boss machine gun, SMG, LMG, rifle) held two or three shots; a
  waveform sheet showed it and they were cut to the first shot or rebuilt from single-shot takes.
- The first Godot import failed because the sound manager preloaded files that weren't imported yet.
- A guest's new collider stood on one slot machine's play spot; checked that it can still be played from beside them.

**Testing performed**
New tests, all passing: gun sounds 28/28, inspect flow 15/15, boss height 4/4, solid props and clear routes 20/20,
slot screen (reels stop 0 px off the payline, screenshots). Regression: parse check (0 bad), shooting range 11/11,
Proving Grounds 10/10, hub 25/25, wallet 34/34, player 23 + 17 + 25, grapple rope 16/16.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 15: Mizo's aliens animated and re-skinned; tutorial waves in the Proving Grounds

- **Date:** 2026-12-12
- **Type:** Branch merge + animation + texturing + enemy AI + level scripting + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Godot 4.7, numpy / Pillow, CC0 creature sounds
- **Team member:** Mohamed Ashraf

**Task description**
Mizo pushed three enemies (Scout, Gunner, Brute) with alien models on the `mizo` branch. They had to be merged,
textured in the game's gritty style, rigged and animated, and some of them used as a tutorial in the Proving Grounds.

**Prompt / instruction used**
"my friend pushed on branch called mizo , he made 3 enemies and had 3 models for them and he wnated me to texture
them and u rig it and add animations so merge with his branch and do all of that stuff ater u r done and after that
put some of those enemies in training grounds and texture them with the artstyle we agreed on"

**Relevant output**
- Merged `mizo` (enemy archetypes and the Alien Pack models).
- The pack's models already had a skeleton, so no new rig was needed. Idle, walk, run, attack, hit and death clips
  are generated in code on that rig.
- Gritty re-skin with glowing markings in each alien's neon colour.
- AI:
  - path-finding round cover on an automatically baked navigation mesh;
  - horde separation so packs don't stack;
  - timed claw swipes, eye-spit bolts and a ground slam;
  - an elite Brute;
  - death animation, then dissolve.
- Alien voices made from CC0 creature sounds.
- Proving Grounds: three tutorial alien waves before the boss, with a checkpoint.

**Errors or incorrect suggestions**
- Mizo's `enemy_types.gd` sat in `scenes/levels/`; the working copy moved to `scripts/enemies/`.
- The pack's licence is not recorded yet (see ASSETS.md).

**Testing performed**
Alien test (attacks, paths, deaths, tutorial waves) passing; regression suite passing at the time of the commit.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 16: Yaseen's arena merged; casino-cyberpunk art pass, robot hordes, blood, jazz, final polish

- **Date:** 2026-12-12
- **Type:** Branch merge + level design + art pass + new enemies + audio + VFX + bug fixing + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Godot 4.7, numpy / Pillow / ffmpeg, Quaternius (CC0 robots),
  ambientCG (CC0 textures), Kenney / OpenGameArt (CC0 sounds), incompetech (Kevin MacLeod, CC-BY 4.0 music)
- **Team member:** Mohamed Ashraf

**Task description**
Merge Yaseen's `level-design` branch (the arena: neon slums, bio lab, casino). Make its art match the hub and
Proving Grounds, keeping the first level a cyberpunk casino. Add more animated enemies, including models from the
internet, in hordes, with alien sounds when they shoot. Add realistic, gritty blood when enemies die, chill lounge
jazz in the hub and hot jazz in fights. Then finalise: no bugs, fun and fairly hard, presentable as a real game.

**Prompt / instruction used**
"... merge with level design branch where he made the levels, i want u to then either add more enemies with
animating so rigging and allat and polish the artstyle of the levels and make the artstyle consistent with what we
did to the hub and the training grounds ... add sound effects to the enemies maybe weird sounds the aliens make when
they shoot a gun, make sure theres hords of enemies ... also add music jazzy music that comes from casino change the
jazzy music in the hub into a more chill jazzy vibe and then when fighting starts more hype jazz, make sure when i
kill an enemy theres blood on the floor and it looks realistic and gritty ... first level supposed to be a cyberpunk
casino vibe so get with that vibe and stick to it ... make sure everything is up to the standard of an official game"

**Relevant output**
- **Arena director (`arena.gd`).** Four zones in order:

  | Zone | Gate that opens when it's cleared |
  |---|---|
  | Neon Strip | A |
  | Gene Vault | C |
  | High Rollers' Floor | D and B |
  | The House | none: it ends with the First Descendant boss |

  - Each zone shuts its gates when you enter (walls of red light).
  - Three waves, each with a tip, arrive in packs of 3 to 5 from the zone's edges, with at most 18 alive at once.
  - Spawn spots are checked against the navigation mesh and for room to stand.
  - Clearing a zone opens the next gate, switches the music back to the lounge band and drops health and ammo.
  - A checkpoint per zone survives dying and trips to the hub.
- **Robots.** Four Quaternius CC0 robots, already rigged and animated, in black-and-gold casino-security liveries
  on PaintedMetal textures:
  - Crawler: a kamikaze that also blows up when shot and hurts the enemies round it.
  - Enforcer: fires 3-round bursts.
  - Drone: hovers and strafes.
  - Juggernaut (elite): a 5-bolt fan and a stomp.

  Each robot has bit-crushed sounds for attacking, hurting, dying and idling.
- **Gore (`Gore`).**
  - Hits leave small splashes.
  - Deaths leave a wet blood pool that spreads out over a second, with sprays and a burst of droplets. Robots leave
    black oil; training dummies leave nothing.
  - The decal textures are generated (albedo, normal and ORM maps). At most 120 stay; the oldest fade out.
- **Music.**
  - `AudioManager.set_mood()` crossfades between two playlists: lounge (Lobby Time, Bossa Antigua) in the hub and
    between fights, and combat (Hot Swing, Fast Talkin) when a fight starts.
- **Arena art pass.**
  - Neon Strip: wet street.
  - Gene Vault: green-lit bio-lab deck.
  - High Rollers' Floor: marble-and-brass checker floor, chandeliers, gold slot-machine rows, and a burgundy vault
    with gold pillars and card tables.
  - Brick outer walls with neon bands, neon signs over the gates, an energy-barrier shader for locked gates, and
    purple fog and glow.
  - Every casino prop is solid.
- **Death.** Slow motion, "BUSTED", a dark red fade, then a restart at the checkpoint.

**Errors or incorrect suggestions**
- **No spawn spots found at first.** The navigation mesh sits about 0.44 m above the floor, and the baked region
  takes a few frames to apply. The spot check now compares horizontal distance and retries until every zone has
  spots.
- **Music didn't compile.** Preloading the new music before Godot had imported it broke the script. It is now
  loaded by path.
- **Blood didn't look right.** The first blood decals had speckles across the whole square and read too dark. The
  noise is now kept inside the splatter, with a fading border and brighter blood.
- **Drones washed the level out to white.** The Quaternius drone file contains two directional lights, so every
  drone added a sun to the level and turned every prop near the fight white.
  - Found by elimination: screenshots with glow off, with enemies hidden, then one kind at a time.
  - Lights and cameras are now stripped from enemy models.
  - No other model in the project has embedded lights.
- **Pale props bloomed into soft white glows.** The emission on the casino props was dimmed, and the glow threshold
  was raised so only the neon blooms.

**Testing performed**
New: robots 18/18; arena flow (all four zones start, lock, clear and open the right gates, checkpoint restart,
boss finale); death sequence 9/9; screenshots of every zone and of a casino fight with every robot kind.
Regression: see TESTING.md T94 to T102.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task 17: Playtest fixes, the final boss room and volume settings

- **Date:** 2026-12-12
- **Type:** Debugging + gameplay + UI + level design + testing
- **Tool:** Claude Code (AI coding assistant in VS Code), Godot 4.7, numpy / ffmpeg (CC0 Kenney sounds)
- **Team member:** Mohamed Ashraf

**Task description**
Fixes and additions from our own playtests in the last days before submission: a crash on the first kill in the
Arena, an annoying Orbit Seeker sound, the player sometimes standing in a T-pose, a cleaner wave display, a real
final boss in its own room (the First Descendant is the tutorial boss), and volume settings.

**Prompt / instruction used**
"i got a crash when i was testing the game and went to the first level ... Trying to assign an array of type
"Array" to a variable of type "Array[Decal]"", "orbit seeker sound effecf annoying as hell replace it",
"sometimes the main charecter is stuck ina t pose , also the new wave thing is ... make it minimal and dont add
sentences , just add 1st wave on the bottom", "how likely can u make a small room with just one boss with unique
movement, after u finish every room ... u unlock a door to the boss room", "can you also add a setting for the
sound , sound effects and sound for music bar"

**Relevant output**
- Crash fix in `Gore` (B20).
- Orbit Seeker: a soft low "thwump" (low-passed at 2.8 kHz, 0.22 s) instead of a shrill retro laser.
- T-pose fix in `PlayerModel` (B21).
- Waves: only a small "1ST WAVE" / "WAVE CLEARED" caption at the bottom (`HUD.show_wave`, `UiKit.ordinal`).
- THE PIT BOSS (`PitBoss`) in The House, dressed by `HouseRoom` as a turning roulette wheel
  (`shaders/roulette_wheel.gdshader`): it rides the rim like the ball, rattles into a pocket, then a spiral of
  bolts, dice crashing on red circles, a charge down a red lane, or (below half health) a jackpot of bolt rings.
- Volume settings: Music and SFX buses (`default_bus_layout.tres`), `SettingsPanel` in the main and pause menus,
  saved to `user://settings.cfg`.

**Errors or incorrect suggestions**
- The first wave redesign (a centre banner with the tip in a strip at the bottom) was rejected by us as too busy;
  replaced by the minimal caption.
- The first Pit Boss version overshot the rim when rolling out from the hub (B22).
- The selected settings row hid its slider (cyan on cyan); the slider is drawn dark on the selected row.
- A test of the hub reported a failure only because mouse aiming doesn't work in headless mode; it passes in a
  window.

**Testing performed**
New tests, all passing: decal list across scene changes, T-pose hunt (0 frames), wave caption, Pit Boss (all
seven states, phase two, stays on the wheel, hurts the player, arena cleared), volume settings (13 checks).
Regression: parse check, arena flow, Proving Grounds, hub, death, gun sounds, robots.

**Student modifications** *(team)*

**What was learned** *(team)*

**Why suggestions were accepted / modified / rejected** *(team)*

---

## Task template

- **Date / Type / Tool / Team member:**

**Task description**

**Prompt / instruction used**

**Relevant output**

**Student modifications**

**Testing performed**

**Errors or incorrect suggestions**

**Final implementation**

**What was learned**

**Why suggestions were accepted / modified / rejected**
