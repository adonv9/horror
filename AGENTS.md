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
- Do not replace or redesign the monsters. The tall one is invulnerable.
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
- `-s t_ends.gd` every station pipe and wire ends in something solid, signs touch walls. Check joints to upright pipes separately.
- `-s t_through.gd` station pipes, wires and signs against props. `-s t_inside.gd` the same idea for the street.
- With a window: `godot --audio-driver Dummy --resolution 1280x720 --path . -s t_pics.gd` writes `pic_*.jpg` (`-- in` or `-- out` for one level). `t_hands.gd` and `t_hit.gd` do the hands and monsters.
- With a window and nothing else running: `t_perf.gd` and `t_stutter.gd` for speed.

## Now
- Preserve the Stage 2 Larch Street map in town.gd. The station exit is (13,20) facing the police entrance. Keep the six road ends, memorial, tram shelter, planted beds and separate lobby pickup shelf. These existing street lamps are intentional.
- Use F1 or F10 for lighting and jumps. Run t_debug.gd, t_mag.gd, t_play.gd and t_larch.gd after changes. Hold R to inspect with the new pistol rig.
- The yard chase continues into the nested PlatformSix project in desktop source runs. Test it separately with --path PlatformSix -s t_route.gd. The exported build still needs a packaged transition.
- The service knife and inventory use service_knife.scn. The left torch is held high. Equip slot 3 to replace a battery. At zero charge the beam goes dark.
- Right palm fitted around the lower Cransh grip. Bare hands use smooth shading without glove textures. ADS sits 5% below center. t_mag.gd checks alignment of sights and shot ray.
- Cransh previews guide both magazines from below with the support hand. Run t_insertion.gd and t_sleeves.gd. Shared arm skin uses a light warm tint.
- Imported clips > Cransh Hold A–D previews three lowered grips and the source framing. C is the preview default. Play Cransh previews five clips on Last Service arms via cransh_hand.gd. Run t_clips.gd after changes. Pickup, inventory and gameplay now use Cransh.
- In Animation Room, F1 > Pistol tests offers Auto, Full and Quick reloads with 3 shot mixes. t_mag.gd exercises previews and ammo.
- F1 > Animation Room loads a neutral 16 x 22.4 m test space with gear. Jump again to clear creatures and refill.
- Grip update. E handles world interactions. Tab or I opens inventory. Esc during gameplay opens pause_menu.gd with persisted master volume. The breaker adds a ground crawler. F1 flight lands on clear floor.
- In F1 Animation Room choose Knife 1�3 to preview and equip Quick jab, Long reach or Low thrust. Timing is in loadout.gd. Test with t_thrust.gd. View-model materials stay separate from the world pistol. The route and F1 tests passed with health assists in t_play.
- Larch Square update. Keep the police route and yard in sync with t_play.gd. Six street closures sit in front of return facades. Town window batches split the glass surface from its frame. Train and shop panes use Station.glazing. Game.strike checks the nearest reachable pane before dealing damage.
- Train tunnels and service walks are scenery beyond the platform. Hall pillars are tiled and station lighting uses paired strips. The two steam valve assemblies in dressing.gd still trigger pipe joint warnings in t_ends and t_through.
- Loading bay update. Undertow for exploration, Wire for release and the escape, Slow Dread on the rush. Metal Pulse and Fast Pursuit alternate randomly on walkers. Default steps B, walker A, doll B.
- The two overhead patrols are now ground crawlers. Guarded side lanes branch from the escape route.
- Night update on bb87ed5. Hold right mouse to aim, R to reload a held pistol, 3 then R to fit a battery. `soundtrack.gd` selects footsteps A–D and voices A–C by index. The music in the game is original.
- Three tall ones and three additional outdoor dolls. Phone call locks input. Four dolls in the yard track your position, then chase you through the north passage. The automated run reached the end with health assists.
- Check Forward+ on real hardware, mix by ear and playtest the chase. The street overlap test timed out. Three earlier lamp sounds (ballast0-2.wav) still need licence confirmation or replacement before release.


