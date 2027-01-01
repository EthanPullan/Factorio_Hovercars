# Jet Car art

The Jet Car is the base game's car with parts added. The body and landed wheels are
the original pixels; the hover wheels, rear jet, glow and hidden suspension are
rendered in Blender at the game's angle and layered in.

The sheets in `graphics/` are derived from Wube's art. Wube keeps the rights to it,
and allows it inside a mod under https://www.factorio.com/terms-of-service, so the
repo's licence does not cover those images. Leave this `art/` folder out of the mod zip.

## Rebuild
Needs `pip install bpy pillow numpy` and a copy of the game's
`data/base/graphics/entity/car` folder (not stored here).

    export CAR_DIR=/path/to/car
    cd art
    for j in id patch jet g0 g1 g2 g3 g4 g5 g6 m0 m1 m2 m3 m4 m5 m6 rings; do
      python parts.py $j renders 0:64
    done
    python pack.py ../graphics
    python flames.py ../graphics
    python icons.py ../graphics 54

That is about 1,400 small renders, roughly 12 minutes on 4 cores when run in parallel.
Direction 0 is north, going clockwise. `graphics/jet-car-sheets.json` has every
sheet's frame size, columns and shift.

## Jet Tank
Made the same way from the game's `data/base/graphics/entity/tank` folder. The tracks
swing out and lie flat to fly. Hull and tracks are baked into one picture per step, so
that the turret, which the game draws, stays above both.

    export TANK_DIR=/path/to/tank
    ALL=$(seq -s, 0 63)
    for j in id patch twin Ag A0 A1 A2 A3 A4 A5 A6 Am0 Am1 Am2 Am3 Am4 Am5 Am6; do
      python tank_parts.py $j renders $ALL
    done
    python tank_sheets.py ../graphics
    python tank_icons.py ../graphics 54

About 7 minutes on 4 cores with three jobs in parallel. `graphics/jet-tank-sheets.json`
has the sizes, shifts and the two nozzle positions. The B, C and `one` jobs are the looks
that were not picked.

### Artillery gun
A gun that rises out of the turret to fire, drawn by script above the turret.

    for s in 1 2 3 4 5 6 7 8 9 10 11; do
      python gun_parts.py gun$s renders $ALL; python gun_parts.py shadow$s renders $ALL
    done
    python gun_fx.py ../graphics
    python gun_sheets.py ../graphics

About 9 minutes with three jobs in parallel. `graphics/jet-tank-gun-sheets.json` has the
sizes, shifts and the muzzle's position.

### Siege walls
Low plates that drop round the parked tank, drawn by script over the body and under the turret.

    for s in 1 2 3 4 5 6; do
      python wall_parts.py w$s renders $ALL; python wall_parts.py m$s renders $ALL
    done
    python wall_sheets.py ../graphics

Sizes and shift are in `graphics/jet-tank-walls.json`.

## Pictures for the mod page
`python publish.py` puts the finished sheets together into the shortcut icons
and the README's pictures in `docs/images/`. It needs `CAR_DIR`, but not Blender.
`thumbnail.png` is a crop of an in-game screenshot.
