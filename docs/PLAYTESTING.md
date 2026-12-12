# Pistol Stargate: Playtesting Report

## Links

- **Playable build (Windows):** https://drive.google.com/file/d/1VZGlFS-eRH_Wzjay8mTVwlh_GiusO24U/view?usp=sharing
- **Demo video:** https://www.youtube.com/watch?v=CxYxx2_LKxQ
- **Source code:** https://github.com/YA533N/PistolStargate

## How we playtested

Each session, a team member played the current build from the main menu through the content that existed at the time, with no cheats, and noted every problem and every moment that felt wrong. Each issue was then fixed, and an automated or manual test was added to docs/TESTING.md so it could not come back. The three sessions below are the playtests recorded in our MCP journal (Tasks 14 and 17) and in the final-build session.

## Playtest form (used for every session)

| Field | What is recorded |
|---|---|
| Session | Number, date, build tested |
| Tester | Who played |
| Scope | Which levels and features were played |
| Goals | What the session was meant to check |
| Observations | What the tester saw, felt and reported |
| Issues found | Each problem, with severity (High / Medium / Low) |
| Changes made | What was changed because of the session |
| Verification | How the change was tested afterwards |

## Playtest 1: Proving Grounds and hub

| Field | Entry |
|---|---|
| Session | 1, 2026-12-12, build with the hub, the Proving Grounds and the First Descendant |
| Tester | Mohamed Ashraf |
| Scope | Wake-up, hub (slot machines, props), Proving Grounds tutorial waves and boss fight |
| Goals | Check that the tutorial boss is fair, that guns feel good, and that the hub's interactions work |
| Observations | Standing on top of the low cover walls made the player untouchable: the boss could not shoot up. Guns had no sound, so shooting felt weightless. Walking over a gun in the middle of a fight popped its item card up over the action. The text during the wake-up felt unnecessary. Imported props in the hub and Proving Grounds could be walked through. The slot machine screen looked broken: reels pushed to one side and symbols cut off |
| Changes made | The boss's bullets now follow the player's height; every gun got its own sound from CC0 firearm recordings; E on a floor gun now opens the item card (walking over it only shows the name); wake-up text removed; colliders added to every imported prop; slot machine screen rebuilt with fixed reel cells, a payline and a paytable |
| Verification | New automated tests all pass: gun sounds 28/28, inspect flow 15/15, boss height 4/4, solid props 20/20, slot screen (reels stop exactly on the payline) |

**Issues found**

| Issue | Severity |
|---|---|
| Boss cannot hit a player standing on cover | High |
| No gun sounds | High |
| Item card covers the screen mid-fight | Medium |
| Props can be walked through | Medium |
| Slot machine screen layout broken | Medium |
| Wake-up text unnecessary | Low |

## Playtest 2: Full run before submission

| Field | Entry |
|---|---|
| Session | 2, 2026-12-12, build with the hub, the Proving Grounds and the first version of the Arena |
| Tester | Mohamed Ashraf |
| Scope | Full run: hub, Proving Grounds, Arena |
| Goals | Play the game end to end as a player would and find anything that breaks the run |
| Observations | The game crashed on the first kill in the Arena after coming from the Proving Grounds. The Orbit Seeker's shot sound was shrill and annoying. Sometimes the main character stood in a T-pose. The wave announcements were long sentences that got in the way. The Arena had no proper ending: the First Descendant was only the tutorial boss. There was no way to change the volume |
| Changes made | Crash fixed (bug B20); Orbit Seeker given a soft low sound; T-pose fixed (bug B21); waves now shown as a small "1ST WAVE" / "WAVE CLEARED" caption; a final boss room, The House, with the Pit Boss added after the three zones; Master, Music and Sound effects volume bars added to Settings |
| Verification | Crash test (kill enemies, change level, kill again): no error; T-pose test: 0 frames in the T-pose (4,368 before); Pit Boss test T103 passes; volume settings saved and restored |

**Issues found**

| Issue | Severity |
|---|---|
| Crash on first kill after changing level | High |
| Player stuck in a T-pose | High |
| No final boss to end the game | High |
| No volume settings | Medium |
| Wave text too long and distracting | Low |
| Orbit Seeker sound annoying | Low |

## Playtest 3: Final build

| Field | Entry |
|---|---|
| Session | 3, 2026-12-12, the exported Windows build (PistolStargate.exe) |
| Tester | Mohamed Ashraf |
| Scope | Full run in the release build, focused on difficulty and the Arena |
| Goals | Check the difficulty and the economy in the build players will get |
| Observations | Ammo was never scarce: ammo pickups lay around the levels and dropped from normal kills, so the Infinite Pistol did not matter much and the game felt too easy. During the Arena's waves the player could walk back into the portal home and skip the fight |
| Changes made | Ammo now comes only from the Infinite Pistol (its jackpot, and 2 ammo when it hits an elite or boss); ammo caches removed from the levels; bosses recharge the pistol instead of dropping ammo; the pistol recharges itself if every gun is dry for 6 s so the player can never get stuck. The Arena's portal home is sealed (red "SEALED" label, no veil) while a zone's fight is on and reopens when the zone is cleared |
| Verification | Test T107: 40 kills with ordinary guns drop no ammo, the boss spills 2 ammo when hit by the pistol, the dry recharge works. Test T108: the portal stays sealed during waves and reopens after the zone. Build re-exported and re-tested |

**Issues found**

| Issue | Severity |
|---|---|
| Ammo too plentiful; the Infinite Pistol barely mattered | High |
| Arena waves could be skipped through the portal home | Medium |

## Summary of what playtesting changed

| Area | Before | After |
|---|---|---|
| Combat feel | Silent guns, boss beatable from the top of a wall | A unique sound per gun, a boss that tracks the player's height |
| UI | Item card popping up mid-fight, long wave text | Item card on E only, minimal wave captions, volume settings |
| Stability | Crash after changing level, T-pose | Both fixed and covered by tests |
| Structure | No real ending | Final boss room with the Pit Boss |
| Difficulty | Ammo everywhere | Ammo only from the Infinite Pistol, Arena fights cannot be escaped |
