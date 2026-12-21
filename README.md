# Last Service

At 02:17, Larch Street station is closed and the gate to the street has no power. Find the maintenance pass, reset the breaker, and cross the north exit to reach the street. The phone light drains its battery, sprinting drains stamina, and creatures hear hurried footsteps. Duck around corners when a cry gives away your position. The dolls patrol the ceiling, speed up as they chase you, and drop when they get close. Break line of sight long enough and they slow down. Listen for nearby breathing and look for grit falling from the ceiling.

Working on it with Claude or Codex? Both read [AGENTS.md](AGENTS.md) first.

**Last Service** is a short first-person 3D survival horror prototype for desktop. Its original station and story use [artist-made creature models, textures, and recorded sound](CREDITS.md). Contains sudden sounds, flickering lights and camera shake.

## Larch Square integration

The station leads directly onto the south end of Larch Street. Follow the marked road to the police station or visit the grocery and tram stop. In development builds, use F1 or F10 to jump to Street or change the lighting.

The desktop editor build opens Platform Six after the yard chase. Its first run imports the nested project, which may take a minute. To prepare it ahead of time, run `godot --headless --path PlatformSix --import` from the repository root. The preview ends at the lift grille. Standalone exports currently end after the chase.

## Play

1. Install the standard [Godot 4 editor](https://godotengine.org/download/). Tested with Godot 4.8.
2. Extract the project ZIP or clone the repository.
3. In the Godot Project Manager, choose **Import** and select `project.godot`.
4. Press **F5** to start in the maintenance room.

With Godot available on the command line, run `godot --path .` from the project directory.

| Control | Action |
| --- | --- |
| WASD | Move |
| Mouse | Look |
| Shift | Sprint |
| Left click | Attack |
| E | Pick up, read or interact |
| Mouse wheel | Cycle owned items in either direction and lower the inventory |
| 1 | Equip the knife |
| 2 | Equip the Talon after finding it |
| 3 | Equip the Cransh after finding it |
| G | Reload the pistol |
| Tab or I | Raise or lower your inventory |
| F | Toggle the flashlight without changing weapons |
| R | Tap to reload or hold to inspect the pistol magazine. |
| B | Fit a spare battery |
| H | Use a medkit |
| Tab then left click | Use an item in the inventory, such as a spare battery or a medkit |
| Space or Enter | Skip the opening text, then skip waking up |
| - and + | Darker or brighter picture |
| Esc | Pause, adjust master volume or resume |
| F1 or F10 | Test menu: jump to places, spawn monsters, fly (not in released builds) |
| Enter | Resume after pausing, or restart after the run ends |

You start with a knife. Find the Talon and Cransh on separate stools in the equipment locker on the way to the platform. Each keeps its own magazine. Ammo boxes add six rounds to their shared reserve.

A full battery lasts about 130 seconds with the flashlight on. Look for battery packs on stands throughout the station. Pick up a pack with **E** and carry up to three. The four lights in the inventory indicate its remaining charge. Medkits are green tins on stands. Carry up to two. Each restores three of your five health marks after about a second. There are three in the station and three around Larch Street. For asset information, see [Credits](CREDITS.md).

## Horror update

Walk and sprint use distance-based footsteps at about 2 and 3 steps per second. Scroll through knife, pistol and phone. Drawing takes 0.35 seconds. Swapping cancels a reload. Listen for a crunch and a cry on contact. The five marks on the lower left appear after taking damage. Each hit grants 1.08 seconds of protection. At two marks or less a heartbeat and red edges persist.

The tall one is invulnerable. Avoid it. The doll's voice carries up to 18 metres and the movement sound cuts off at 8.5 metres. Listen for dragging feet, fading room tone and clicks from failing lights. Ceiling bulbs break when a pursuing doll crawls through them.

## Locker update

There is one vented steel locker on the north wall of the east-west hall just before the turn to the maintenance desk (station grid x 3, z 7). Stand about one and a half metres away, face the locker and hold the left mouse button. Drag left to pull the door open from outside. Release to stop it. Step back if the door hits you. Walk in using WASD and turn to face the slats. Drag left to close the door from inside. Drag right to leave. The torch stays on unless you press F.

A pursuit gives you 2.3 seconds to shut the door. There is one 50% roll per entry. On a search, the nearest pursuer approaches and forces the door open. Otherwise pursuers retreat slowly. An open door gives you away.

The walker uses short bursts of speed. Monsters can now strike every 1.32 seconds. Knife misses have a soft swish. The access pass has a printed ID, stripe and barcode. Battery pickup and battery fitting have distinct handling sounds. R installs a spare. There are six battery pickups in the station.

## Basement update

The flashlight fades throughout its charge and sputters below 10%. Watch the four charge indicators and the spare packs in the inventory. Only available interactions produce HUD text. The opening dialogue is audio only.

Three short title cards play once per launch. Two notes, one above the bench in the first room and one beside the maintenance desk, explain what happened. E reads a note and pauses the game. All story text is in `story.gd`.

Knife strikes rotate through a diagonal cut, backhand and thrust. Damage is checked at contact. A knife hit can interrupt an enemy only once every 2.2 seconds, so standing still and slashing gets you hurt. Nearby dolls have louder voices and skittering sounds. A chasing doll breaking a bulb makes a loud glass sound throughout the stage. There are also sudden bursts of vapour from damaged pipes. Start with a low headphone volume.

The metal locker has dark hardware and its door remains manually draggable. Watch for a crossed-out eye, old ventilation fans, filing shelves and pressure pipes to find your way back through the basement. The maintenance pass sits on the lit desk.

## Design references

- [Frictional Games, 9 Years, 9 Lessons on Horror](https://frictionalgames.com/2019-10-9-years-9-lessons-on-horror/) informed the use of uncertain offscreen cues and quiet intervals.
- [Doll Blader listing](https://lineage2wiki.org/c4/monster/) and supplied screenshots informed the pale hair and antique dress palette.
- [Godot 4.8 release notes](https://godotengine.org/releases/4.8/) discuss audible interaction feedback. This project uses [3D sound attenuation](https://docs.godotengine.org/en/stable/classes/class_audiostreamplayer3d.html).
