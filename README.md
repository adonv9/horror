# Last Service: Blender files

Made with Blender 5.3. All textures are inside the .blend files. The game itself is on the `main` branch: https://github.com/adonv9/horror

Get these files with Git LFS installed (it comes with Git for Windows):
`git clone -b blender-files --single-branch https://github.com/adonv9/horror.git horror-blender`
Keep this folder next to the game folder, not inside it. Makers and licences of the models are in the game's `CREDITS.md`.

- `last-service-station.blend`: the subway station, train, monsters and the dead.
- `last-service-town.blend`: the street level with its rooms, taken from the game.
- `last-service-street.blend`: the detailed street the new house fronts and street parts come from.
- `scripts/`: the Python scripts that built the scenes and the Godot scripts that export and pack them.

Notes for Claude or Codex
- These are whole scenes, not one file per model. List object names first; do not print everything (up to 2,700 objects).
- Simplest way to change one model: select it, export only it as .glb into the game's `assets/` folder, run Godot's `--import`, then place it in the script that uses it.
- Blender (x, y, z) is (x, z, -y) in Godot.
- The scripts are for reference. They contain folder paths from the owner's PC and need working data that is not included, so change the paths before running any.
- Follow the rules in the game's `AGENTS.md`.
