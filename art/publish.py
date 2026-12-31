"""Make the pictures for the mod page: python publish.py, run from this folder.

Everything is put together from the finished sheets in ../graphics, plus the gun and
shadow from the base car (CAR_DIR, see README.md). Writes:
  ../thumbnail.png                          144x144, the mod's picture in the game and on the portal
  ../graphics/jet-car-shortcut-56.png, -24  the remote's button in the shortcut bar
  ../docs/images/                           pictures for the README; not in the release zip
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

import base_car
import exhaust

ROOT = Path(__file__).resolve().parent.parent
GRAPHICS = ROOT / "graphics"
DOCS = ROOT / "docs" / "images"
SHEETS = json.loads((GRAPHICS / "jet-car-sheets.json").read_text())
SIZE = (base_car.CW, base_car.CH)
CENTRE = (base_car.OX, base_car.OY)
FOLDED, WHEELS_DOWN = 0, 7
ORANGE, BLUE, GREEN = (1, 0.55, 0.1), (0.15, 0.4, 1), (0.35, 0.8, 0.2)
_files = {}


def frame(name, index):
    """One frame of a sheet, placed on a canvas the size of base_car's."""
    sheet = SHEETS[name]
    rows_before = 0
    for file_name, _, _, rows in sheet["files"]:
        row, column = divmod(index, sheet["columns"])
        if row < rows_before + rows:
            break
        rows_before += rows
    if file_name not in _files:
        _files[file_name] = Image.open(GRAPHICS / file_name).convert("RGBA")
    width, height = sheet["width"], sheet["height"]
    left, top = column * width, (row - rows_before) * height
    canvas = Image.new("RGBA", SIZE)
    x = round(CENTRE[0] + sheet["shift_px"][0] * 2 - width / 2)
    y = round(CENTRE[1] + sheet["shift_px"][1] * 2 - height / 2)
    canvas.paste(_files[file_name].crop((left, top, left + width, top + height)), (x, y))
    return canvas


def tint(image, colour):
    pixels = np.asarray(image).astype(np.float32)
    pixels[..., :3] *= colour
    return Image.fromarray(pixels.astype("uint8"))


def from_floats(pixels):
    return Image.fromarray((np.clip(pixels, 0, 1) * 255 + 0.5).astype("uint8"))


def car(direction, step, colour):
    """The car without its shadow or glow. Direction: 0-63, clockwise from north."""
    image = frame("hull", direction)
    image.alpha_composite(tint(frame("hull-mask", direction), colour))
    image.alpha_composite(from_floats(base_car.turret(direction)))
    image.alpha_composite(frame("gear", direction * 8 + step))
    image.alpha_composite(tint(frame("gear-mask", direction * 8 + step), colour))
    return image


def add_exhaust(background, direction, number, position, look):
    centre = (position[0] + CENTRE[0], position[1] + CENTRE[1])
    under = np.asarray(background.convert("RGB")).astype(np.float32) / 255
    background.paste(from_floats(exhaust.draw(under, look, number, direction, centre)).convert("RGB"))


def add_rings(background, direction, position):
    glow = np.asarray(frame("rings", direction)).astype(np.float32)
    light = Image.fromarray((glow[..., :3] * glow[..., 3:] / 255).astype("uint8"))
    box = (*position, position[0] + SIZE[0], position[1] + SIZE[1])
    under = np.asarray(background.crop(box).convert("RGB")).astype(np.int32)
    background.paste(Image.fromarray(np.clip(under + np.asarray(light), 0, 255).astype("uint8")), box)


def draw_car(background, position, direction, step, colour, number=0, look="default"):
    """Draw a car with its shadow, which slides away as the wheels fold."""
    height = 1 - step / WHEELS_DOWN
    shadow = from_floats(base_car.shadow(direction))
    alpha = shadow.getchannel("A").point(lambda a: a * 0.5)
    black = Image.new("RGBA", SIZE, (0, 0, 0, 255))
    black.putalpha(alpha)
    slide = round(40 * height)
    background.paste(black, (position[0] + slide, position[1] + slide), black)
    burning, behind = step == FOLDED, exhaust.placement(direction)[2]
    if burning and behind:
        add_exhaust(background, direction, number, position, look)
    image = car(direction, step, colour)
    background.paste(image, position, image)
    if burning and not behind:
        add_exhaust(background, direction, number, position, look)
    if burning:
        add_rings(background, direction, position)


def ground(width, height, seed=3):
    """Plain sandy ground, made from noise rather than from the game's tiles."""
    random = np.random.default_rng(seed)
    total = np.zeros((height, width), np.float32)
    for cell, weight in ((160, 1.0), (60, 0.7), (18, 0.45), (5, 0.3), (1, 0.2)):
        noise = random.random((height // cell + 2, width // cell + 2)).astype(np.float32)
        total += weight * np.asarray(Image.fromarray(noise).resize((width, height), Image.BICUBIC))
    total = (total - total.mean()) / total.std()
    return from_floats(np.array([0.36, 0.28, 0.19]) * (1 + 0.09 * total[..., None])).convert("RGB")


def banner():
    image = ground(1280, 400)
    draw_car(image, (20, 25), 10, WHEELS_DOWN, BLUE)
    draw_car(image, (448, 25), 10, FOLDED, ORANGE, look="rocket")
    draw_car(image, (846, 25), 54, FOLDED, GREEN, look="nuclear")
    image.save(DOCS / "banner.png", optimize=True)


def exhausts():
    """One car for each kind of fuel, with its name."""
    looks = (
        ("smoky", "Wood and coal"), ("organic", "Spoilage"), ("solid", "Solid fuel"),
        ("rocket", "Rocket fuel"), ("nuclear", "Nuclear fuel"), ("fusion", "Fusion drive"),
    )
    width, height = 420, 330
    image = ground(3 * width, 2 * height)
    text = ImageDraw.Draw(image)
    font = ImageFont.load_default(24)
    for index, (look, label) in enumerate(looks):
        left, top = index % 3 * width, index // 3 * height
        draw_car(image, (left + 30, top), 10, FOLDED, ORANGE, look=look)
        text.text((left + 20, top + 290), label, font=font, fill="white", stroke_width=2, stroke_fill="black")
    image.save(DOCS / "exhausts.png", optimize=True)


def landing():
    background = ground(*SIZE)
    steps = [FOLDED] * 10 + list(range(1, 7)) + [WHEELS_DOWN] * 10 + list(range(6, 0, -1))
    frames = []
    for number, step in enumerate(steps):
        image = background.copy()
        draw_car(image, (0, 0), 10, step, ORANGE, number)
        frames.append(image.crop((4, 30, 384, 330)))
    palette = frames[0].quantize(255)
    frames = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    frames[0].save(DOCS / "landing.gif", save_all=True, append_images=frames[1:], duration=80, loop=0, optimize=True)


def thumbnail():
    y, x = np.mgrid[0:SIZE[1], 0:SIZE[0]]
    distance = np.hypot((x - 190) / 200, (y - 175) / 180)[..., None]
    shade = np.clip(1 - distance * 0.75, 0.12, 1)
    image = from_floats(np.array([0.30, 0.36, 0.42]) * shade).convert("RGB")
    draw_car(image, (0, 0), 10, FOLDED, ORANGE)
    square = image.crop((4, 12, 4 + 320, 12 + 320))
    square.resize((144, 144), Image.LANCZOS).save(ROOT / "thumbnail.png", optimize=True)


def shortcut(size):
    """A flat dark symbol like the game's own shortcut buttons: the car seen from above."""
    big = 16 * 56
    shape = Image.new("L", (big, big))
    draw = ImageDraw.Draw(shape)

    def scaled(*values):
        return [v * 16 for v in values]

    def points(*pairs):
        return [(px * 16, py * 16) for px, py in pairs]

    draw.line(points((14, 17), (42, 17)), fill=255, width=4 * 16)
    draw.line(points((14, 36), (42, 36)), fill=255, width=4 * 16)
    draw.polygon(points((23, 5), (33, 5), (36, 14), (36, 38), (32, 43), (24, 43), (20, 38), (20, 14)), fill=255)
    draw.polygon(points((24, 45), (32, 45), (28, 55)), fill=255)
    for cx in (11, 45):
        for cy in (17, 36):
            draw.ellipse(scaled(cx - 9, cy - 9, cx + 9, cy + 9), fill=255)
            draw.ellipse(scaled(cx - 4.5, cy - 4.5, cx + 4.5, cy + 4.5), fill=0)
    draw.rounded_rectangle(scaled(24, 13, 32, 23), 2 * 16, fill=0)
    image = Image.new("RGBA", (size, size), (20, 20, 20, 255))
    image.putalpha(shape.resize((size, size), Image.LANCZOS))
    image.save(GRAPHICS / f"jet-car-shortcut-{size}.png", optimize=True)


if __name__ == "__main__":
    DOCS.mkdir(parents=True, exist_ok=True)
    banner()
    exhausts()
    landing()
    thumbnail()
    shortcut(56)
    shortcut(24)
