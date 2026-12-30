# Factorio_Hovercars
Factorio Mod that adds post mech armour jet cars.

Needs Factorio 2.1 and Space Age.

## Try it from this repo
Link or copy this folder into your Factorio mods folder as `jet-car`,
then restart the game. The mods folder is:

- Windows: `%appdata%\Factorio\mods`
- macOS: `~/Library/Application Support/factorio/mods`
- Linux: `~/.factorio/mods`

In a test save, these console commands (they disable achievements for that save)
give you a fuelled start:

    /c game.player.insert{name="jet-car"}
    /c game.player.insert{name="rocket-fuel", count=10}

## Making a release zip
Leave out `art/`. It holds the scripts that made the pictures in `graphics/`, not
anything the game loads.
