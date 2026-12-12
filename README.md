# Pistol Stargate

**Play it:** [Windows build (OneDrive)](https://1drv.ms/u/c/17aefb613ef884f2/IQBM6Fp934GWQ4ZWoRh64ELOAQ-EtAwxSGazlFaZcxQbics?e=m2XRZt) · **Watch it:** [demo video](https://www.youtube.com/watch?v=CxYxx2_LKxQ) · **Source:** [github.com/YA533N/PistolStargate](https://github.com/YA533N/PistolStargate)

Isometric bullet hell looter shooter set in space. DMET 909 final team project.

Team: Yaseen Gadalla, Mohamed Ashraf, Moataz Hegazi

## Getting started

1. Install **Godot 4.7** (standard or .NET build both work, since the project is GDScript only).
2. Clone the repo, open Godot, choose **Import**, and pick `project.godot`.
3. Press **F5** to run. The game starts at the main menu.

### Windows build

`export_presets.cfg` has a **Windows Desktop** preset that writes one self-contained `PistolStargate.exe` (the game
data is embedded) to `builds/windows/`, which git ignores. It needs the Godot 4.7.2 export templates (Editor >
Manage Export Templates). From the command line:

    Godot_v4.7.2-stable_mono_win64_console.exe --headless --path . --export-release "Windows Desktop" builds/windows/PistolStargate.exe

Docs for the GDD: [level maps, progression and screen flow](docs/LEVELS.md), [testing and bugs](docs/TESTING.md),
[AI (MCP) journal](docs/MCP_JOURNAL.md), [performance](docs/PERFORMANCE.md), [asset credits](docs/ASSETS.md).

### VS Code (godot-tools extension)

- Install the recommended extension `geequlim.godot-tools` (VS Code prompts you to).
- Create `.vscode/settings.json` (it's gitignored, because each teammate's path differs):
  ```json
  { "godotTools.editorPath.godot4": "C:\\path\\to\\Godot_v4.7.2-stable_mono_win64.exe" }
  ```
- In Godot: **Editor > Editor Settings > Text Editor > External**: turn on *Use External Editor*, set
  *Exec Path* to `Code.exe`, and set *Exec Flags* to `{project} --goto {file}:{line}:{col}`.
- Keep the Godot editor open while coding. godot-tools talks to its language server for autocomplete.
- Run and debug from VS Code with the **Launch Pistol Stargate** configuration.

## Controls

| Action | Input |
|---|---|
| Move | WASD / arrow keys |
| Aim | Mouse |
| Jump | Space |
| Dash | Shift |
| Slide | Ctrl / C |
| Grapple | Right mouse |
| Shoot (semi-auto: click, automatic: hold) | Left mouse |
| Swap weapon | Q / mouse wheel |
| Select weapon slot | 1 / 2 / 3 |
| Talk to NPCs / next dialogue line | E |
| Inspect a weapon on the floor (then E equip, Q / Esc leave it) | E |
| Buy at the bar or relic stand / spin a slot machine | E |
| Answer a dialogue question | Click, or 1 / 2 |
| Pause | Esc |
| Debug cheats (debug builds only) | F1 hurt, F2 heal, F3 add chips and relics, **F4 weapon test menu**, F5 random weapon, F6 training dummy, F7 give/charge Infinite Pistol, F8 refill ammo |

## Weapons and loot

- Weapons are `WeaponData` resources in `resources/weapons/`, listed in `scripts/weapons/weapon_library.gd`.
  To add one: import the model, make a `.tres` (copy an existing one), and add it to `WeaponLibrary.ALL`.
- Rarity tiers (Borderlands colours): Common (white), Uncommon (green), Rare (blue), Epic (purple),
  Legendary (orange), plus the special Infinite tier. Weapons on the floor glow with a beam in their rarity
  colour; walking up to one shows its name and "[E] Inspect" above it, and E pauses the game on its item card
  (silhouette, rank, damage, stats vs your gun, effect, what it replaces) to equip it or leave it.
- Every gun has its own shot sound (real firearm recordings and sci-fi layers, `tools/audio/make_gun_sfx.py`).
- The player holds 2 weapons plus the **Infinite Pistol**. It one-shots any normal enemy, which then drops
  2-3 weapons, ammo and cash. It recharges after 7 kills with other guns, and a missed shot returns to the chamber.
- **Ammo only comes from the Infinite Pistol**: its jackpots, and the ammo an elite or boss spills when the pistol
  hits it. Normal kills, cleared zones and the levels themselves give none. Bosses charge the pistol at 75% and 50%
  health, and if every gun and the pistol are empty for 6 seconds the pistol recharges itself, so a dry player is
  never stuck.
- **F4 opens the weapon test menu** (debug builds): equip any weapon or spawn it on the floor, spawn a
  training dummy, the chicken or the boss, refill ammo, charge the pistol, drop a jackpot, Infinite Health (take no damage).

## The hub

The casino of the Stargate prison, where every run starts (the player wakes up here) and where you come back
after each level:

- **The bar** (Dee): four guns for chips, restocked after every level. **The relic stand** next to it (Madame
  Fortuna): relics for relic gems, each with a perk (faster dash recharge, faster fire, more ammo, more chips from style).
- **Slot machines**: 5 chips a spin. Brick the bouncer at the door explains the place.
- **The yard** outside: the fenced training yard with the movement course and a **shooting range** of
  unkillable dummies to try a new gun on, the red carpet to the arena portal, containers, a junkyard and
  breakable crates (shoot them or dash into them for chips).

## Story flow so far

Title screen (press any button) → Play → wake up in the hub (no weapon) → talk to Pickle-yo (the alien) → he teleports you to the **Proving Grounds**
(`scenes/levels/proving_grounds.tscn`) → he gives you the Infinite Pistol → shoot the chicken → grab its
weapons → three tutorial waves of his "pets" (Scouts, Gunners, a Brute) → fight THE FIRST DESCENDANT among spike
traps and low walls → portal back to the hub → the **Arena** portal on the red carpet.
Dying restarts at the waves or the boss, whichever you'd reached.

## The Arena

`scenes/levels/arena.tscn` (layout by Yaseen, `scripts/levels/arena.gd`): the Lucky Stargate's back lots, a
cyberpunk casino overrun by aliens, fought through as four zones behind gates. Walk into a zone and the gate shuts
behind you; enemies come in packs from its edges, wave after wave (up to 18 at once); clear it and the next gate
opens:

1. **The Neon Strip** (south, where you arrive), 2. **the Gene Vault** (the bio-lab, east), 3. **the High Rollers'
Floor** (the casino, west), 4. **the House** (the room in the middle, behind the door that opens last): no waves,
just the final boss, **THE PIT BOSS** (`PitBoss`), a giant gold slot machine ringed by dice, on a turning roulette
wheel (`HouseRoom`, `shaders/roulette_wheel.gdshader`). It rides the wheel's rim like the ball, rattles into a
pocket, then plays a game: a spiral of bolts, giant dice crashing down on red circles, a charge across the wheel
down a red lane, or (below half health, "DOUBLE OR NOTHING") a jackpot of bolt rings with gaps. The First
Descendant stays the Proving Grounds' tutorial boss.

Dying, or going back to the hub (the portal in the west of the strip) and returning, restarts you at the zone you'd
reached (`GameState.arena_checkpoint`). The portal home is sealed (red "SEALED" sign, no veil) while a zone's fight
is on, so the waves can't be skipped; it opens again when the zone is cleared.

## Enemies

`scripts/enemies/enemy_types.gd` (`EnemyTypes.spawn(context, kind, position)`):

- **Aliens** (Mizo's models, re-skinned and animated by us): **Scout** (fast clawing packs), **Gunner** (keeps its
  distance and spits bolts), **Brute** (elite, slams the ground).
- **Casino security robots** (Quaternius, CC0, repainted): **Crawler** (kamikaze; shoot it in a crowd and it takes
  its neighbours with it), **Enforcer** (3-round bursts), **Drone** (flies and circles), **Juggernaut** (elite: a fan
  of bolts from range, a stomp up close).

Every enemy has its own attack, hurt, death and idle sounds; aliens bleed and robots leak oil onto the floor
(`scripts/systems/gore.gd`). Music (`AudioManager.set_mood`) is chill lounge jazz in the hub and between fights and
hot swing while you fight.

## Project structure

```
assets/        art, audio, fonts (raw files only, no scripts)
  textures/    every texture, one folder per asset (metal_044a/, railgun/, chicken/, ui/ ...)
  materials/   Godot materials built from those textures
  models/      characters/, environment/, weapons/
resources/     data files: weapons/ (one WeaponData .tres per gun)
shaders/       rarity beams, dissolve, casino floor, gate barrier and other shaders
scenes/        .tscn files (Godot's equivalent of Unity prefabs)
  levels/      hub, proving_grounds, arena, props/ (spike trap)
  player/  enemies/  pickups/  ui/  systems/
scripts/       .gd files, mirroring scenes/
  player/  enemies/  weapons/  pickups/  ui/  systems/  levels/
docs/          MCP journal, test cases, bug log
```

Autoloads (global singletons): `GameState` (currencies, the player's weapons between scenes, tutorial and arena progress),
`DebugCheats` (cheat keys and the F4 menu), `Transition` (screen fades between scenes) and `AudioManager` (music moods,
one-shot sounds).

Physics layers: 1 world, 2 player, 3 enemies, 4 player projectiles, 5 enemy projectiles, 6 pickups.

## Conventions

- Files and folders use `snake_case` (`camera_rig.gd`). Nodes and `class_name` use `PascalCase`.
- Distances from the GDD are in **grid units**. Convert them with `Grid.to_world()`
  (1 grid unit = 2 m, set in `scripts/systems/grid.gd`).
- Reusable pieces are their own scene and script (for example `Health` goes on the player and every enemy).
- Mark GDD values that aren't final as `placeholder` in comments.

## Git workflow

- Don't commit `.godot/`. Do commit `.import` and `.uid` files, because Godot needs them to keep references intact.
- Work on a branch per feature (`feature/weapon-switching`) and merge to `main` through a PR.
- Two people editing the same `.tscn` at once causes painful merges, so say who owns which scene.
