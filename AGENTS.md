# Last Service: notes for Claude, Codex and people

First-person horror game. Godot 4.8, GDScript only, Forward+ renderer. No build step.
**Read this file first and open only the scripts your task needs.** The whole game is about 7,700 lines; you rarely need more than two files.

## Working together
1. `git pull` before you start. One person works on a file at a time: say which ones in the chat with the other person.
2. Make the change, run the tests that fit (below), and look at a picture of anything visual.
3. Update **Now** at the bottom of this file in a few lines, replacing what is no longer true. Keep this file under 120 lines.
4. Commit with a clear message and push only when the person you work for says so.

## Catching up without reading everything
- Read this file, then `git log --oneline -5` and `git diff --stat ORIG_HEAD HEAD` right after a pull that brought changes: that lists what changed in a few lines.
- Need details? `git diff ORIG_HEAD HEAD -- town.gd` for one file only. Never diff or list `assets/`.
- Find things with a search (`git grep -n "func tower" -- "*.gd"`) and read about 60 lines around the hit, not the whole file.
- Do not open pictures, `.import`, `.uid`, `.tscn`, `.scn` or `.res` files unless the task is about them. Filter test output to the lines named below.

## Rules from the owner
- Nothing may pass through or float off anything else: bodies, props, signs, pipes, walls. Check after every placement.
- No "butter" (smooth, plastic) graphics. Dirty, low-poly, grimy, wet. The mood to aim for is Cry of Fear. Never use files from that game.
- Do not replace or redesign the monsters. All of them can be killed, for now.
- No street lights; lamps only on walls. Tall city buildings. An open street with a shop you can walk into.
- Dark, but never too dark to see. No second basement: the first one opens onto the street.
- What the basement belongs to stays a mystery.
- The dead are seated, slumped, bloody and clawed. The ticket clerk lies face down on the counter.
- It must run smoothly. The game is meant for public release: assets must be CC0, or CC-BY with credit in `CREDITS.md`.
- Show pictures of visual work and ask for feedback.

## Where things are
| File | What it does |
| --- | --- |
| `game.gd` | Main loop: modes (`wake`, `scene`, `play`, `read`, `pause`, `dead`, `won`), input, damage, level change (`enter_town`) |
| `station.gd` | Level 1: map in `LANES`, walls, pipes, signs (`enamel`, `make_sign`), and all shared helpers: `box`, `prop`, `piece`, `scanned`, `grimy`, `material` |
| `rooms.gd` | Platform, hall, canteen, ticket office, the dead (`dead_person`), blood (`stain`), wall wires, `dress()` |
| `train.gd`, `dressing.gd` | The train; small station props, stains, hanging cables |
| `town.gd` | Level 2, extends `station.gd`: map in `TOWN_LANES`, house fronts (`house`), street parts, shop, police station, story steps |
| `yard.gd`, `still.gd`, `doll.gd` | The last scene and the girl |
| `stalker.gd`, `reaction.gd`, `nursery.gd` | Monsters: 0 watcher, 1 crawler, 2 ceiling doll, 3 baby, 4 tall one; hit reactions; the baby's rooms |
| `player.gd`, `loadout.gd`, `arm.gd`, `pocket.gd`, `phone.gd` | Movement and torch; knife and pistol; hands; inventory |
| `story.gd`, `cutscene.gd`, `waking.gd` | Notes, speech, endings; black-bar scenes; waking up |
| `mood.gd` | Light, fog, reflections and colour. Change the look here |
| `grime.gdshader`, `grime_thin.gdshader` | Dirt, rain streaks and puddles on every surface. Keep the two alike; the second is two-sided |
| `debug.gd` | F1 menu, test runs only |
| `warm.gd` | Draws each level unseen while loading, so nothing stutters later |

Maps are text: one character is a 3.2 m square (`CELL`). `#` is solid. `at(cell)` gives its middle, `cell_at(position)` the reverse. `stage` is 1 for the station and 3 for the town.
Baked files: `assets/real/dead/*.res` (the dead), `station_dress.scn` (tiles, ribs, rubble, paper), `street_kit.scn` (arches, pipes, lamps, kerbs). They come from Blender scenes kept on the separate branch `blender-files` (580 MB, needs Git LFS). Only get them to reshape a model: `git clone -b blender-files --single-branch https://github.com/adonv9/horror.git horror-blender`, next to the game folder, never inside it. Read the README there first.

## Running
`godot` stands for your Godot 4.8 program.
- First time and after adding assets: `godot --headless --path . --import`
- Play: `godot --path .` and press **F1** to jump to any place, spawn monsters, fly, or turn off dying.

Tests. The first group needs no window and can run side by side:
- `godot --headless --fixed-fps 60 --audio-driver Dummy --path . -s t_play.gd -- 1` plays the whole game. Look for `END won`.
- `-s t_room.gd` monsters in the first room. `-s t_debug.gd` the F1 menu.
- `-s t_ends.gd` every station pipe and wire ends in something solid, signs touch walls. Six known ends are fine: two cross pipes joined to upright ones, two fan pipes.
- `-s t_through.gd` station pipes, wires and signs against props. `-s t_inside.gd` the same idea for the street.
- With a window: `godot --audio-driver Dummy --resolution 1280x720 --path . -s t_pics.gd` writes `pic_*.jpg` (`-- in` or `-- out` for one level). `t_hands.gd` and `t_hit.gd` do the hands and monsters.
- With a window and nothing else running: `t_perf.gd` and `t_stutter.gd` for speed.

## Now (2026-12-19)
- Done: new look from Blender in both levels, 15 different dead people, new street fronts, full renderer, F1 menu, signs and pipes fixed. An automated run finishes the whole game.
- Not checked: overlaps on the street (`t_inside.gd` has never finished a run) and speed since the new street went in. Before that it was about 5-6 ms a frame on an RTX 5060.
- Known gaps: three lamp sounds (`assets/ballast0-2.wav`) have no confirmed licence and must be replaced before release. Wet floors reflect less than in the Blender pictures. The new renderer needs a better graphics card than the old one.
