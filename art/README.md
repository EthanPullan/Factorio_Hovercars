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

## Pictures for the mod page
`python publish.py` puts the finished sheets together into the shortcut icons
and the README's pictures in `docs/images/`. It needs `CAR_DIR`, but not Blender.
`thumbnail.png` is a crop of an in-game screenshot.
