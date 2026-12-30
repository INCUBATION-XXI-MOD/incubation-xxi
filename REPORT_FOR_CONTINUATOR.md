# Incubation XXI: report for whoever continues

As of 30 December 2026. Work on this project has ended because the result did not meet its
owner's expectations. This report says what works, what does not, and where to start if you
want to do it better. Polish version: `RAPORT_DLA_KONTYNUATORA.md`.

## In short
- Goal: bring the look and sound of *Incubation* (1997) up to date. Rules, numbers, enemy AI and missions stay as they were.
- Base: the Godot remake by n0madic (MIT), https://github.com/n0madic/IncubationRemake.
- Works: all 84 missions start (checked on earlier test builds, not on the last one).
- Main reason for stopping: the picture. The last overall visual score was 4.5 out of 10; the bar was 6.
- Unknown: whether the campaign can be finished. The test driver won missions C100 and C101 and reached C102 and C103, but never won C103. Missions from C104 on and both endings were not checked by normal play.

## What is in this repository
| Folder | Content |
|---|---|
| `IncubationRemake-master/` | the remake with our changes: game, tools, format documentation, tests |
| `XXI_Century_Mod_Build/` | scripts that build graphics, sound and packs; map recipes (`xxi_worlds/`) |
| `XXI_Century_Mod_Build/xxi_runtime/live/xxi_video/` | 12 AI-made cutscenes (17 December versions, silent) |

## What is not here, and why
- **Data of the 1997 game.** You need your own legal copy (we tested the GOG release).
- **The finished XXI graphics and sound packs** (about 2.5 GB). They exist only in the tester package, which is not public. Some textures were made from pixels of the original, and some material licences were never settled. Without these packs the game looks essentially like the base remake.
- **The newer cutscenes with narration and sound.** Their sound comes from ElevenLabs, and the terms for a public release were not fully checked.
- **The driver that plays missions, and the test records.** They are tied to the owner's computer.

Groups in the tester package that must be remade before any publication:

| Group | Files |
|---|---|
| world materials `xxi_mat_i00/maps` | 14 |
| `godot_hd_mat_proto` | 6 |
| weapon strip on the marine textures (albedo, normal, orm) | 3 per model |
| pictures `briefing_r2/hero_C_*` | 75 (redrawn on 26 December; origin of the new ones not fully traced) |

The provenance list covered 3,805 files, of which 1,883 had a full entry. An entry does not mean the licence was verified.

## Visual score (1-10, bar 6)
Given by an independent AI critic on in-game screenshots, 26-27 December. Players did not rate it.

| At the bar | Below the bar |
|---|---|
| portraits 7 | arrows 5.5 |
| "Location" picture 7 | marines 4.5-5 |
| campaign cards 6 | counters 4.5, squad screen 4.5 |
| campaign map pictures 6 | recruiting 4, light shafts 4, map 161: 4 |
| briefing 6 | mission list 3.5 |
| | large aliens 3, map 156: 2.5 |

The mission select, recruiting, campaign select, item list and upgrade screens were improved after that. There is no new overall score for them.

## What was checked
| Check | Result |
|---|---|
| Direct start of 84 missions | 84/84 on earlier builds (QA01/QA02) |
| Clean install of the last package (QA06) | works, file hashes match, game files and saves untouched |
| Save, load and effects after a restart | 28/28 |
| Frame time across 84 mission starts (QA02) | 67 of 20,160 samples above 13 ms |
| Frame time in combat | p95 12.86 ms, but single stalls of up to about 0.58 s |
| Automated tests | 16 failures in 10,629 checks, the same on the old and new version; 8 of 18 fixture files are missing |
| Sound | technical checks only; nobody listened to all of it |

## Where to start
1. **Run the remake from this repository** (steps in `README.md`).
2. **Settle whether C103 can be won.** Lee and Bakee must survive 12 turns. The driver's best attempts failed after turn 9. A person can simply play it. Untested ideas: retreat later, defend from the north in pairs, move the reinforcements up.
3. **Play on:** C104, the campaign forks, both endings.
4. **Remake the characters,** marines and aliens. This is the largest visual gap. Soft, toy-like shapes and stiff poses need a 3D artist more than another round with a generator.
5. **Make new world materials.** Maps 156 and 161 look weak because their set relies on 256 px texture pages from 1997. Four attempts to fix map 156 were dropped.
6. **Remove the combat stalls,** most of which come right after a movement playback.
7. **Track licences from the first file.** Adding them at the end did not work.

Known defects are listed in `KNOWN_ISSUES.md`.

## What we learned
- Upscaling 1997 textures does not produce a modern picture, and it leaves the rights problem in place. Draw new ones.
- Image generators did better on flat pictures (portraits, cards, briefings) than on 3D characters.
- After two failed attempts, starting over beats adjusting.
- Finish one mission completely before touching the rest. Spreading the work over every map diluted it.
- Keep the original mode and the overrides apart, so the XXI parts can be switched off.

## Rights
This is a non-commercial fan project. The names, world, characters and missions belong to the owners of the game and are not covered by this licence. Do not publish data converted from your copy. Details: `LICENSE.md`, `CREDITS_AND_LICENSES.md`.
