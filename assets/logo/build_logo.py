#!/usr/bin/env python3
# Builds the picture that shows while the game sets up: a heart in its case of liquid, over the lettering of words.svg. The heart is
# the model of the game, rendered by Sculta. All of the symbol is shaded with dots of a few inks. Needs Pillow and numpy, and Chrome
# to draw the lettering:
#   CHROME=/path/to/chrome assets/logo/build_logo.py
# logo.webp is the whole picture. pump.webp has the inside of the case again, FRAMES times side by side and below each other, as the
# heart beats and the bubbles rise. logo_view.gd draws it over the first.
import json, math, os, pathlib, subprocess, tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

here = pathlib.Path(__file__).parent
root = here.parent.parent
SIZE = (1600, 1000)
BACK = (8, 8, 10)
# How wide a dot of the shading is, how many are in the symbol each way, and its middle on the page.
DOT = 3
GRID = 232
MIDDLE = (800, 322)
EYE, TARGET, FOV = np.array([84.0, -36.0, 40.0]), np.array([0.0, 0.0, 15.6]), 33.5
# The parts of heart.sculta, in the colors of the game.
HEART = {"heart": (226, 48, 58), "artery": (255, 84, 62), "vein": (86, 104, 226), "crimson": (190, 40, 70), "coronary": (255, 176, 84)}
BAYER = np.array([[0, 32, 8, 40, 2, 34, 10, 42], [48, 16, 56, 24, 50, 18, 58, 26], [12, 44, 4, 36, 14, 46, 6, 38], [60, 28, 52, 20, 62, 30, 54, 22],
                  [3, 35, 11, 43, 1, 33, 9, 41], [51, 19, 59, 27, 49, 17, 57, 25], [15, 47, 7, 39, 13, 45, 5, 37], [63, 31, 55, 23, 61, 29, 53, 21]]) / 64.0
# Pictures of the moving part, how many of them stand in a row, and how many beats they show.
FRAMES, ROW, BEATS = 24, 6, 2
DOTS = np.tile(BAYER, (GRID // 8, GRID // 8))
down, along = np.mgrid[0:GRID, 0:GRID] / GRID


def render(source):
    camera = {"eye": EYE.tolist(), "target": TARGET.tolist(), "up": [0, 0, 1], "width": GRID * 4, "height": GRID * 4, "fov_y_degrees": FOV}
    with tempfile.TemporaryDirectory() as tmp:
        cam, model, out = (pathlib.Path(tmp, name) for name in ("cam.json", "model.sculta", "out.png"))
        cam.write_text(json.dumps(camera))
        model.write_text(source)
        subprocess.run([root / "tools/sculta/sculta", "render", "--scene", "--camera", cam, "--out", out, model], check=True, stdout=subprocess.DEVNULL)
        return np.asarray(Image.open(out).convert("RGB"), float)


# Where a point of the model is in the grid.
def spot(x, y, z):
    ahead = (TARGET - EYE) / np.linalg.norm(TARGET - EYE)
    right = np.cross(ahead, [0, 0, 1])
    right /= np.linalg.norm(right)
    way = np.array([x, y, z]) - EYE
    scale = GRID * 0.5 / math.tan(math.radians(FOV * 0.5)) / way.dot(ahead)
    return (GRID * 0.5 + way.dot(right) * scale, GRID * 0.5 - way.dot(np.cross(right, ahead)) * scale)


def inside(points):
    mask = Image.new("L", (GRID, GRID))
    ImageDraw.Draw(mask).polygon(points, fill=255)
    return np.asarray(mask) > 0


symbol = np.zeros((GRID, GRID, 4), "uint8")


# One of the inks, dark to light, for each dot. level is 0 to 1, for all of them or for each.
def fill(mask, inks, level):
    step = np.clip(np.floor(np.broadcast_to(level, DOTS.shape) * (len(inks) - 1) + DOTS * 0.98), 0, len(inks) - 1).astype(int)
    symbol[mask] = np.dstack([np.array(inks, "uint8")[step], np.full(DOTS.shape, 255, "uint8")])[mask]


# The three sides of a box that can be seen from here: its front, the side to the left, and its top.
def box(wide, deep, low, high):
    x, y = wide / 2, deep / 2
    return ([spot(x, -y, low), spot(x, y, low), spot(x, y, high), spot(x, -y, high)],
            [spot(-x, -y, low), spot(x, -y, low), spot(x, -y, high), spot(-x, -y, high)],
            [spot(-x, -y, high), spot(x, -y, high), spot(x, y, high), spot(-x, y, high)])


def lines(corners, color, width):
    picture = Image.fromarray(symbol, "RGBA")
    ImageDraw.Draw(picture).line(corners + corners[:1], fill=color + (255,), width=width, joint="curve")
    symbol[:] = np.asarray(picture)


def slab(low, high):
    front, side, top = box(23, 31, low, high)
    fill(inside(front), IRON, 0.72 - along * 0.35)
    fill(inside(side), IRON, 0.3)
    fill(inside(top), IRON, 1.0 - along * 0.3)


IRON = [(24, 27, 34), (78, 88, 102), (148, 159, 172), (228, 233, 237)]
SEA = [(4, 38, 46), (8, 82, 88), (22, 142, 138), (92, 214, 196)]
# The heart: its own shading in the inks of each part.
model = (root / "assets/sculta/heart.sculta").read_text() + "".join(f"\n{part} = {part} | color({r / 255}, {g / 255}, {b / 255})" for part, (r, g, b) in HEART.items())
shot = render(model + "\n")
sky = render("speck = box(0.001, 0.001, 0.001, at=(0, 400, 900))\n")
wide = Image.fromarray(((np.abs(shot - sky).max(axis=2) > 5) * 255).astype("uint8")).filter(ImageFilter.MedianFilter(5))
hold = shot * 1.0
# In the grid, where it is widest and what it is pressed toward.
HUB = spot(0, 0, 11)


# How hard the upper and the lower chambers are pressed, a part of the way through a beat.
def squeeze(beat):
    def press(start, length):
        t = (beat - start) / length
        return math.sin(math.pi * t) if 0 < t < 1 else 0.0
    return press(0.08, 0.2), press(0.2, 0.36)


# The render of the heart and its mask with the chambers pressed. The vessels at the top stay where they are.
def pressed(beat):
    upper, lower = squeeze(beat)
    size = GRID * 4
    y, x = np.mgrid[0:size, 0:size] / 4.0
    deep = np.clip((y - (HUB[1] - 34)) / 30, 0, 1)
    part = np.clip((y - (HUB[1] - 6)) / 16, 0, 1)
    much = 1 + deep * ((1 - part) * upper * 0.10 + part * lower * 0.13)
    from_x = np.clip((HUB[0] + (x - HUB[0]) * much) * 4, 0, size - 1).astype(int)
    from_y = np.clip((HUB[1] + (y - HUB[1]) * (1 + (much - 1) * 0.7 * part)) * 4, 0, size - 1).astype(int)
    return hold[from_y, from_x], np.asarray(wide)[from_y, from_x]


# The bounds of the light on the heart, from the picture where it rests, so it does not flicker.
bounds = None


# The symbol a part of the way through all the frames.
def draw_symbol(turn):
    global bounds
    symbol[:] = 0
    slab(-3.4, 0)
    front, side, top = box(17.6, 25.6, 0.6, 29.0)
    fill(inside(front), SEA, 0.78 - down * 0.72)
    fill(inside(side), SEA, 0.5 - down * 0.5)
    fill(inside(top), [SEA[2], SEA[3], (206, 250, 238)], 0.55 + 0.3 * np.sin(along * 60 + down * 25 + turn * math.tau))
    shot, cover = pressed(turn * BEATS % 1.0)
    mask = np.asarray(Image.fromarray(cover).resize((GRID, GRID), Image.BOX)) > 127
    small = np.asarray(Image.fromarray(shot.astype("uint8")).resize((GRID, GRID), Image.BOX), float)
    light = small.max(axis=2) / 255
    hue = small / np.maximum(small.max(axis=2, keepdims=True), 1)
    paints = np.array(list(HEART.values()), float)
    nearest = np.linalg.norm(hue[:, :, None] - (paints / paints.max(axis=1, keepdims=True))[None, None], axis=3).argmin(axis=2)
    bounds = bounds or np.percentile(light[mask], (4, 97)).tolist()
    low, high = bounds
    level = np.clip((light - low) / (high - low), 0, 1) ** 1.2 - (down - 0.5) * 0.5
    for i, paint in enumerate(paints):
        fill(mask & (nearest == i), [tuple(paint * 0.2), tuple(paint * 0.55), tuple(paint), tuple(paint + (255 - paint) * 0.45)], np.clip(level, 0, 1))

    # Bubbles, light on the glass, and its edges.
    picture = Image.fromarray(symbol, "RGBA")
    draw = ImageDraw.Draw(picture)
    # Each rises to where the next one of its column was.
    for y, high_up, r, count in [(-10.3, 6.0, 2, 3), (-10.7, 4.0, 1, 2), (10.0, 9.0, 2, 2), (8.6, 4.5, 1, 2), (6.8, 3.4, 1, 1)]:
        for i in range(count):
            z = 1.5 + (high_up - 1.5 + 27.0 * (i + turn) / count) % 27.0
            a, b = spot(8.8, y + 0.4 * math.sin(z * 0.9), z)
            draw.ellipse([a - r, b - r, a + r, b + r], outline=(206, 250, 238, 255))
    symbol[:] = np.asarray(picture)
    for left, right in ((7.6, 9.6), (5.8, 6.5)):
        streak = inside([spot(9.5, left, 4), spot(9.5, right, 4), spot(9.5, right + 2, 30), spot(9.5, left + 2, 30)])
        symbol[streak & (DOTS < 0.2)] = (226, 255, 248, 255)
    for part in box(19, 27, 0, 32.6):
        lines(part, (170, 240, 226), 2)
    slab(32.6, 35)


draw_symbol(0.0)
page = Image.new("RGB", SIZE, BACK)
# A flat sun behind the case.
sun = Image.new("L", (SIZE[0] * 4, SIZE[1] * 4))
ImageDraw.Draw(sun).ellipse([(c + s * 262) * 4 for s in (-1, 1) for c in MIDDLE], fill=255)
page.paste((240, 145, 58), mask=sun.resize(SIZE, Image.LANCZOS))
part = Image.fromarray(symbol, "RGBA").resize((GRID * DOT, GRID * DOT), Image.NEAREST)
page.paste(part, (MIDDLE[0] - part.width // 2, MIDDLE[1] - part.height // 2), part)
with tempfile.TemporaryDirectory() as tmp:
    out = pathlib.Path(tmp, "words.png")
    subprocess.run([os.environ.get("CHROME", "google-chrome"), "--headless", "--no-sandbox", "--default-background-color=00000000", "--hide-scrollbars", "--window-size=1600,420", f"--screenshot={out}", (here / "words.svg").as_uri()], check=True, stderr=subprocess.DEVNULL, stdout=subprocess.DEVNULL)
    name = Image.open(out).convert("RGBA")
page.paste(name, (0, 580), name)
page = page.crop((80, 30, 1520, 990))
page.save(here / "logo.webp", quality=92, method=6)

# Only what changes from one frame to the next.
frames = []
for i in range(FRAMES):
    draw_symbol(i / FRAMES)
    frames.append(symbol.copy())
moves = np.any([np.any(one != frames[0], axis=2) for one in frames], axis=0)
rows, columns = np.where(moves.any(axis=1))[0], np.where(moves.any(axis=0))[0]
top, left, wide_, high_ = rows[0], columns[0], columns[-1] - columns[0] + 1, rows[-1] - rows[0] + 1
sheet = Image.new("RGBA", (wide_ * DOT * ROW, high_ * DOT * (FRAMES // ROW)))
for i, one in enumerate(frames):
    cell = Image.fromarray(one[top:top + high_, left:left + wide_], "RGBA").resize((wide_ * DOT, high_ * DOT), Image.NEAREST)
    sheet.paste(cell, (i % ROW * cell.width, i // ROW * cell.height))
sheet.save(here / "pump.webp", lossless=True, method=6)
corner = [MIDDLE[0] - part.width // 2 + left * DOT - 80, MIDDLE[1] - part.height // 2 + top * DOT - 30]
print("LOGO OK, the moving part is at %d, %d" % tuple(corner))
