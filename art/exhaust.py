"""Place the painted flames behind the jet, with the same numbers control.lua uses."""
import math
from pathlib import Path

import numpy as np
from PIL import Image

GRAPHICS = Path(__file__).resolve().parent.parent / "graphics"
WIDTH, HEIGHT, COLUMNS, FRAMES = 128, 320, 8, 16
TILE = 64  # pixels
TO_CENTRE = (HEIGHT / 2 - 24) / TILE  # from the nozzle to the middle of the picture
DEFAULT_TINT = (0.35, 0.6, 1)
_sheets = {}


def placement(direction):
    """Nozzle, flame direction (both in tiles, y down) and whether the car hides the flame's base."""
    angle = 2 * math.pi * direction / 64
    nozzle = (0.070 - 1.589 * math.sin(angle), -0.313 + 1.124 * math.cos(angle))
    along = (-0.998 * math.sin(angle), 0.706 * math.cos(angle) + 0.050)
    return nozzle, along, math.cos(angle) < 0


def _frame(name, number):
    if name not in _sheets:
        path = GRAPHICS / f"jet-car-{name}.png"
        _sheets[name] = Image.open(path).convert("RGBA") if path.exists() else None
    if _sheets[name] is None:
        return None
    row, column = divmod(number % FRAMES, COLUMNS)
    return _sheets[name].crop((column * WIDTH, row * HEIGHT, (column + 1) * WIDTH, (row + 1) * HEIGHT))


def _turn(picture, direction, size, centre, nozzle=None):
    default, along, _ = placement(direction)
    nozzle = nozzle or default
    length = math.hypot(*along)
    x = centre[0] + TILE * (nozzle[0] + along[0] * TO_CENTRE)
    y = centre[1] + TILE * (nozzle[1] + along[1] * TO_CENTRE)
    ux, uy = along[0] / length, along[1] / length  # the picture's "up" on screen
    # For each screen pixel, where to look in the picture.
    a, b, d, e = -uy, ux, -ux / length, -uy / length
    inverse = (a, b, WIDTH / 2 - a * x - b * y, d, e, HEIGHT / 2 - d * x - e * y)
    return picture.transform(size, Image.AFFINE, inverse, Image.BICUBIC)


def draw(canvas, look, number, direction, centre, tint=None, nozzle=None):
    """Draw smoke, then flame, on a float RGB array whose car centre is at `centre`.
    `nozzle` replaces the car's nozzle position, for the tank."""
    size = (canvas.shape[1], canvas.shape[0])
    smoke = _frame("smoke-" + look, number)
    if smoke:
        s = np.asarray(_turn(smoke, direction, size, centre, nozzle)).astype(np.float32) / 255
        canvas = canvas * (1 - s[..., 3:]) + s[..., :3] * s[..., 3:]
    f = np.asarray(_turn(_frame("flame-" + look, number), direction, size, centre, nozzle)).astype(np.float32) / 255
    if look == "default":
        f = f * np.array((*(tint or DEFAULT_TINT), 1), np.float32)
    return np.clip(canvas + f[..., :3] * f[..., 3:], 0, 1)
