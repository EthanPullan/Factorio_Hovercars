"""Paint the exhaust flames: flames.py <out>
Each look is 16 looping frames pointing up, 64 px per tile, with the nozzle at (CX, BASE).
control.lua turns and places them, so there are no directions here."""
import os, sys
import numpy as np
from PIL import Image

W, H, N, COLUMNS = 128, 320, 16, 8
CX, BASE = 64, 296          # nozzle centre in the frame
R = 11.5                    # nozzle radius
SS = 2                      # paint at twice the size, then shrink
Y, X = np.mgrid[0:H * SS, 0:W * SS].astype(np.float32)
X = (X + .5) / SS - CX
D = BASE - (Y + .5) / SS    # distance from the nozzle

def grid(seed, nx, ny):
    return np.random.default_rng(seed).random((ny, nx)).astype(np.float32)

def value_noise(g, x, y):   # wraps in both axes
    ny, nx = g.shape
    xi, yi = np.floor(x), np.floor(y); fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    x0, y0 = xi.astype(int) % nx, yi.astype(int) % ny; x1, y1 = (x0 + 1) % nx, (y0 + 1) % ny
    return (g[y0, x0] * (1 - fx) + g[y0, x1] * fx) * (1 - fy) + (g[y1, x0] * (1 - fx) + g[y1, x1] * fx) * fy

def flow(seed, t, size, laps=1, octaves=4, x=None):
    """Noise streaming away from the nozzle. It repeats every 320 px, so whole laps loop."""
    x = X if x is None else x
    out, total, amp = 0, 0, 1
    for o in range(octaves):
        cells = max(1, round(H / size * 2 ** o))
        g = grid(seed + o, 64, cells)
        out = out + amp * value_noise(g, x / size * 2 ** o + 13.7 * o, (D / H - (laps + (o > 1)) * t) * cells)
        total += amp; amp *= .55
    return out / total

def smooth(a, b, v):
    v = np.clip((v - a) / (b - a), 0, 1); return v * v * (3 - 2 * v)

def ramp(v, stops):
    """Colour by heat: stops are (heat, (r, g, b))."""
    p = [s[0] for s in stops]
    return np.stack([np.interp(v, p, [s[1][c] for s in stops]) for c in range(3)], -1)

def tongue(t, seed, length, width, ragged, laps=2, size=22, taper=1.0, swell=0.):
    """Heat of a flame: 1 in the core, 0 outside."""
    u = np.clip(D / length, 0, 1.2)
    sway = (flow(seed + 50, t, 60, laps, 2) - .5) * 2 * ragged * 16 * smooth(0, 1, u)
    half = width * (1 + swell * np.sin(np.pi * np.clip(u * 1.4, 0, 1))) * np.clip(1 - u, 0, 1) ** taper + .01
    r = np.abs(X + sway) / half
    n = flow(seed, t, size, laps)
    heat = np.clip(1.15 - r ** 1.5, -2, 1.2) * (1 - .55 * u) - ragged * (1.7 * (1 - n) - .55) * (.25 + u)
    return np.clip(heat, 0, 1) * smooth(-3, 2, D)

def halo(length, width, power=1.6):
    u = np.clip(D / length, 0, 1)
    return np.exp(-(X / (width * (1 + .5 * u))) ** 2) * (1 - u) ** power * smooth(-14, 4, D)

def mouth(size=1.):         # hot disc in the nozzle
    return np.exp(-((X / (R * size)) ** 2 + ((D - 1) / (R * .8 * size)) ** 2) ** 1.5)

def sparks(t, seed, count, length, spread, size=1.3, laps=(1, 2)):
    rng = np.random.default_rng(seed); out = np.zeros_like(X)
    for _ in range(count):
        phase, lap = rng.random(), rng.integers(laps[0], laps[1] + 1)
        p = (phase + lap * t) % 1
        x = rng.normal(0, .45) * spread * (.25 + p) + 3 * np.sin(6.28 * (p * 2 + phase)); d = p * length * rng.uniform(.7, 1)
        out += np.exp(-(((X - x) / size) ** 2 + ((D - d) / (size * 1.8)) ** 2)) * (1 - p) ** .6 * smooth(0, .08, p)
    return out

def smoke(t, seed, start, length, width, spread, density, dark, light, puff=30):
    """Billows that swell and thin out as they drift off."""
    u = np.clip((D - start) / (length - start), 0, 1)
    warp = (flow(seed + 90, t, 48, 1, 2) - .5) * 46 * u
    n = flow(seed, t, puff, 1, 5, X + warp)
    body = np.exp(-((X + warp * .6) / (width + spread * u ** .8)) ** 2 * 1.3)
    a = smooth(.36, .64, n * .72 + body * .42 - .13 * u) * body ** .35 * smooth(0, .1, u) * (1 - smooth(.6, 1, u)) * density
    # light from the upper left, like the game's sprites
    lit = np.clip(.5 + 5 * (n - np.roll(np.roll(n, -3 * SS, 0), -3 * SS, 1)), 0, 1) * .75 + .25 * n
    c = np.array(dark) * (1 - lit[..., None]) + np.array(light) * lit[..., None]
    return np.concatenate([c, np.clip(a, 0, 1)[..., None]], -1)

def glow(rgb, amount): return np.array(rgb, np.float32) * amount[..., None]

FIRE = [(0, (0, 0, 0)), (.22, (.42, .05, 0)), (.5, (.95, .34, .03)), (.78, (1, .72, .2)), (1, (1, .95, .7))]

def smoky(t):
    f = tongue(t, 11, 105, 13, .95, 2, 20, .8, .25)
    a = ramp(f, FIRE) + glow((.55, .16, .02), .45 * halo(90, 20)) + glow((1, .5, .12), sparks(t, 5, 16, 190, 34)) + glow((1, .6, .2), .8 * mouth())
    return a, smoke(t, 21, 24, 300, 15, 40, .95, (.035, .032, .03), (.27, .25, .23))

def organic(t):
    f = tongue(t, 31, 88, 12, 1.05, 2, 17, .7, .35)
    c = [(0, (0, 0, 0)), (.25, (.16, .20, .01)), (.5, (.55, .60, .05)), (.8, (.95, .90, .25)), (1, (1, 1, .72))]
    # spores: slow green motes well past the flame
    a = ramp(f, c) + glow((.28, .38, .03), .4 * halo(85, 20)) + glow((.55, 1, .18), 1.1 * sparks(t, 8, 26, 270, 52, 1.7, (1, 1))) + glow((.9, .9, .3), .7 * mouth())
    return a, smoke(t, 41, 18, 285, 14, 42, .66, (.12, .13, .045), (.50, .50, .25), 22)

def solid(t):
    f = tongue(t, 51, 158, 12.5, .6, 2, 26, .7, .15)
    base = np.exp(-(D / 24) ** 2) * np.clip(1 - (X / 12) ** 2, 0, 1) * smooth(-3, 2, D)   # blue root of a clean burn
    return ramp(f, FIRE) * (1 - .75 * base[..., None]) + glow((.15, .4, 1), .95 * base) + glow((.6, .22, .03), .5 * halo(140, 19)), None

def rocket(t):
    L = 228; f = tongue(t, 61, L, 13, .2, 3, 30, .55, .1)
    c = [(0, (0, 0, 0)), (.25, (.5, .14, .02)), (.55, (1, .55, .14)), (.85, (1, .86, .5)), (1, (1, 1, .92))]
    # shock diamonds: standing bright knots that shrink along the jet
    s = 27; k = np.round(D / s); dd = np.abs(D - k * s) / (s * .5); size = np.clip(1 - D / (L * .85), 0, 1)
    dia = np.clip(1 - dd * .85 - np.abs(X) / (11 * size ** .5 + .01), 0, 1) * (k >= 1) * size * (.88 + .12 * np.cos(6.283 * (2 * t + k * .3)))
    return ramp(f * .74, c) + glow((1, .95, .8), 1.9 * smooth(0, .45, dia)) + glow((.75, .32, .06), .6 * halo(L, 21)) + glow((1, .9, .7), mouth()), None

def nuclear(t):
    L = 185; f = tongue(t, 71, L, 11, .22, 2, 30, .6, .3)
    c = [(0, (0, 0, 0)), (.3, (.02, .30, .03)), (.6, (.18, .95, .16)), (.85, (.65, 1, .5)), (1, (.95, 1, .88))]
    # rings of hot gas that widen as they leave
    ring = 0
    for i in range(4):
        p = (i / 4 + t) % 1; d = 12 + p * (L - 10); w = 11 + 13 * p; th = 2 + 1.5 * p
        q = np.sqrt((X / w) ** 2 + ((D - d) / (w * .36)) ** 2)
        ring = ring + np.exp(-((q - 1) * w / th / 1.6) ** 2) * (1 - p) ** .8 * smooth(0, .1, p)
    return ramp(f, c) + glow((.25, 1, .2), .8 * ring) + glow((.06, .5, .05), .8 * halo(L, 27)) + glow((.7, 1, .6), mouth()), None

def fusion(t):
    L = 262; u = np.clip(D / L, 0, 1); on = smooth(-2, 3, D) * (1 - smooth(.8, 1, u))
    core = np.exp(-(X / (3.6 * (1 - .55 * u))) ** 2) * on * (.92 + .08 * np.sin(6.283 * (D / 40 - 4 * t)))
    # two strands of plasma winding round a needle-thin beam
    wind = 0
    for q in (0, np.pi):
        ph = 6.2832 * (D / 64 - 2 * t) + q; w = 11 * (1 - .75 * u) * smooth(0, .06, u) + 1
        wind = wind + np.exp(-((X - w * np.sin(ph)) / 1.9) ** 2) * (.6 + .4 * np.cos(ph)) * on * (1 - u) ** .5
    return glow((.86, .72, 1), 1.25 * core) + glow((.95, .25, 1), .95 * wind) + glow((.34, .10, .85), .75 * halo(L, 16, 1)) + glow((.9, .75, 1), 1.1 * mouth()), None

def default(t):             # grey; the script tints it
    f = tongue(t, 81, 165, 12, .3, 2, 28, .7, .15)
    v = np.clip(f ** 1.15 + .38 * halo(150, 19) + .8 * mouth(), 0, 1)
    return np.repeat(v[..., None], 3, -1), None

LOOKS = dict(smoky=smoky, organic=organic, solid=solid, rocket=rocket, nuclear=nuclear, fusion=fusion, default=default)

# Width and length of each look, compared to how it is painted above.
SIZE = dict(smoky=(.88, .72), organic=(.88, .72), solid=(.88, .74), rocket=(.85, .60), nuclear=(.85, .66), fusion=(.85, .55), default=(.88, .74))

def shrink(a): return a.reshape(H, SS, W, SS, a.shape[2]).mean((1, 3))
def edge(a):                # fade to nothing at the frame's border
    y, x = np.mgrid[0:H, 0:W]; m = np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y)); return np.clip(m / 8, 0, 1)[..., None]
def frames(name):
    global X, D
    full, (wide, long) = (X, D), SIZE[name]
    X, D = X / wide, D / long
    flame, haze = [], []
    for i in range(N):
        a, s = LOOKS[name](i / N)
        a = shrink(np.clip(a, 0, 1)); a = a * edge(a); a[a < .012] = 0; flame.append(a)
        if s is not None:
            s[..., :3] *= s[..., 3:]; s = shrink(s); al = s[..., 3:]; s[..., :3] /= np.maximum(al, 1e-4); s[..., 3:] = al * edge(s); haze.append(np.clip(s, 0, 1))
    X, D = full
    return flame, haze
def sheet(fr):
    a = np.stack(fr); rows = N // COLUMNS
    a = a.reshape(rows, COLUMNS, H, W, -1).transpose(0, 2, 1, 3, 4).reshape(rows * H, COLUMNS * W, -1); return (np.clip(a, 0, 1) * 255 + .5).astype('uint8')

if __name__ == '__main__':
    from concurrent.futures import ProcessPoolExecutor
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    with ProcessPoolExecutor() as pool:
        for name, (flame, haze) in zip(LOOKS, pool.map(frames, LOOKS)):
            Image.fromarray(sheet(flame)).save(f'{out}/jet-car-flame-{name}.png', optimize=True)
            if haze:
                s = sheet(haze); s[s[..., 3] == 0] = 0; Image.fromarray(s).save(f'{out}/jet-car-smoke-{name}.png', optimize=True)
