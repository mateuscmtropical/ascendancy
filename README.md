# Ascendancy

A stylized third-person fantasy action RPG made in Godot 4.7. A colonial town at the center, a generated world around it, and magic that really changes the terrain: trees fall, hills get sliced, craters stay in the ground.

The game is in development. What exists today is the first floor, for a single player. Some of what is shown here (the floor's creatures, the sword, shops, quests and the inventory) still lives on the `combate/animacoes` branch and will reach `main` soon. Internal docs and code comments are in Portuguese.

![The town from above, with the cathedral, the plaza and the mountains behind](docs/readme/vila_alto.jpg)

## Features

- **Town:** a cathedral with a crypt, shops, a guild hall, a manor, a farm, a tavern with a bard playing the lute, and townsfolk walking the streets. Inside the walls is a safe zone: the sword stays sheathed and creatures give up the chase.
- **Generated world:** forests, mountain ranges, rivers, lakes and ruins around the town. The same seed always makes the same world.
- **First-floor creatures:** boars near the town, slimes in the flower fields, wolves and goblins farther out, and bandits in camps of three. More creatures come out at night.
- **Brazilian folklore creatures:** the Boitatá, the Mula sem cabeça (Headless Mule, which you can ride and fly) and the Saci.
- **Combat:** sword and buckler, punches and kicks, dodge roll, target lock-on, and health, mana and stamina bars. Defeated creatures vanish in an effect and leave their loot.
- **Three spells:** a fireball that homes in on the locked target, a cleave that slices trees and hills, and the explosion, with 12 magic circles and a 22-second full charge. The fireball has five charge levels opened by Intelligence, and each one bursts wider and longer than the last (3.4 to 9 m of radius).
- **Four starter spells:** Star Darts, Gust, Frost Spikes and Volt Snap (lightning), cast on the move in chains of three and charged up to four levels, each with an effect of its own.
- **Economy and quests:** inventory, coins, shops with voiced shopkeepers, clothes and weapons with rarity, leveling up, and four hunting quests given by voiced townsfolk.
- **Destruction:** trees, rocks and ruins break into physics pieces, fire spreads through the grass and the ground heals over time. "Restore world", in the menu, puts everything back at once.
- **Sky and weather:** day and night, shooting stars, eclipses, and the storm the explosion calls in, with rain, hail and lightning.

## Screenshots

Taken in game in December 2026.

### The town

| | |
|---|---|
| ![Tree-lined avenue with shops](docs/readme/vila_avenida.jpg) | ![Cathedral facade](docs/readme/vila_catedral.jpg) |

### The world

| | |
|---|---|
| ![The world from above, with a river and a lake](docs/readme/mundo_aereo.jpg) | ![Fields and mountains](docs/readme/mundo_horizonte.jpg) |
| ![View from the mountain top](docs/readme/montanha.jpg) | ![Forest with flowers](docs/readme/floresta.jpg) |
| ![Lake in the middle of the woods](docs/readme/lago.jpg) | ![River between the woods and the fields](docs/readme/rio.jpg) |

### First-floor creatures

| | |
|---|---|
| ![Boars on the road near the town](docs/readme/javalis.jpg) | ![Slimes surrounding the hero](docs/readme/slimes.jpg) |
| ![Wolves at the town entrance](docs/readme/lobos.jpg) | ![A shield goblin; the others vanish after being defeated](docs/readme/goblin.jpg) |

![Bandits attacking at the town gate](docs/readme/bandidos.jpg)

### Folklore

| | | |
|---|---|---|
| ![Mula sem cabeça (Headless Mule)](docs/readme/mula.jpg) | ![Boitatá by the river](docs/readme/boitata.jpg) | ![Saci](docs/readme/saci.jpg) |

### Spells

| | |
|---|---|
| ![Fireball charging, with the circle on the ground and the grass catching fire](docs/readme/magia_bola_1.jpg) | ![Cleave slicing a hill](docs/readme/magia_corte_0.jpg) |

| | |
|---|---|
| ![The explosion fully charged: all 12 magic circles stacked over the target, under the storm it calls in](docs/readme/magia_explosao.jpg) | ![The same charge from the caster's shoulder](docs/readme/magia_explosao_jogador.jpg) |

## How to play

Runs on Windows, macOS and Linux. You need a graphics card with Vulkan support (on macOS, Godot runs it through Metal) and [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) for your system (the standard build, not .NET).

**From the Godot editor (any system):**

1. Clone the repository.
2. Open Godot, choose **Import**, and pick the `project.godot` file. The first time, the assets take a few minutes to import.
3. Press **Run Project** (F5 on Windows and Linux, Cmd+B on macOS).

**From the command line (any system):**

```
godot --path . --import                          # first time only
godot --path .                                   # town and world
godot --path . -- --character=female             # with options, after --
godot --path . -- --wilds                        # only the generated world
```

Replace `godot` with your Godot executable: `Godot_v4.7.2-stable_win64.exe` on Windows, `/Applications/Godot.app/Contents/MacOS/Godot` on macOS, `Godot_v4.7.2-stable_linux.x86_64` on Linux.

On Windows, `jogar.bat` does the same: it uses `tools/Godot_v4.7.2-stable_win64.exe` if it exists (the `tools/` folder is not tracked by git), otherwise `godot` from the `PATH`, and passes the options along.

Options:

| Option | What it does |
|---|---|
| `--character=male` or `--character=female` | skips the character choice |
| `--cinematic` | camera tour of the town |
| `--ruins` | starts at the ruins field |
| `--wilds` | only the generated world, no town |
| `--seed=N` | picks the world seed |

### Controls

| Key | Action |
|---|---|
| W A S D | move |
| Shift / Ctrl | run / walk slowly |
| Space | jump |
| Alt (Option on macOS) | dodge roll |
| Mouse | turn the camera |
| Left button | attack (sword or punch) |
| Right button or G | kick |
| Middle button | lock on to a creature; the mouse switches targets |
| 1 | draw and sheathe the sword |
| Hold Q | spell wheel: the mouse picks, holding the click charges, releasing casts; a starter spell (Star Darts, Gust, Frost Spikes, Volt Snap) goes off on a short click and charges too when the click is held |
| Tap Q, C or the side button of the mouse | cast the starter spell picked last, on the move or in the air: three in a row are a chain and the third is the big one; holding C or the side button charges it, up to the level Intelligence opened, and the right button gives it up |
| E | inventory |
| F | talk, trade, mount and dismount the Mula |
| M | call the Mula |
| L | level up |
| Esc | menu and options |

## For developers

| Folder | Contents |
|---|---|
| `features/` | the game, by topic: `player`, `combat`, `destruction`, `wilds` (the world on screen), `hub` (town), `mobs`, `inventory`, `quests`, `water`, `sky`, `life`, `audio`, `ui` |
| `world/` | world generation |
| `core/` | shared code, such as the settings |
| `art/` | models, textures, shaders and sounds |
| `tools_src/` | scripts that generate the art and sounds, take screenshots and measure fps |
| `tests/unit/` | automated tests ([GUT](https://github.com/bitwes/Gut)) |
| `docs/` | research, plans and images |

Run the suite or one test file after importing the project. The Bash launcher accepts GUT arguments and uses `godot` from the path or the executable specified by `GODOT`.

```sh
bash tools_src/gut_headless.sh
bash tools_src/gut_headless.sh -gtest=res://tests/unit/test_saved_hero.gd
```

When invoking Godot directly, keep `--render-thread safe`. Godot 4.7.2's headless renderer can lose track of mesh handles when rendering runs on a separate thread.

```
godot --headless --render-thread safe --audio-driver Dummy --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit
```

The code is typed GDScript, passes `gdformat` and `gdlint` with no warnings, and every fixed regression gets a test. The full project rules, the order for rebuilding the art in Blender and the details of each system are in [CLAUDE.md](CLAUDE.md).

## License and credits

The code is [MIT](LICENSE). Third-party models, animations, fonts and recordings keep each author's license (CC0, CC BY, CC BY-SA, OFL), listed in [CREDITS.md](CREDITS.md): check there before reusing the art or the sounds.
