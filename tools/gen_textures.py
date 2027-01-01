"""สร้างเทคเจอร์ทั้งหมดของแผนที่ (สี + normal map) แบบต่อขอบได้ไร้รอย  ->  tex/*.webp
ใช้: python3 tools/gen_textures.py [ชื่อ ...]"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(__file__), '..', 'tex')
rng = np.random.default_rng(7)
ALL = {}
def tex(f): ALL[f.__name__] = f; return f

def noise(n, beta=1.6, lo=1, hi=None, sx=1, sy=1):
    """tileable filtered noise 0..1; beta = spectral slope"""
    f = np.fft.fft2(rng.standard_normal((n, n)))
    k = np.fft.fftfreq(n) * n
    r = np.sqrt((k[None] * sx) ** 2 + (k[:, None] * sy) ** 2)
    a = np.where(r < lo, 0, 1 / np.maximum(r, 1) ** beta)
    if hi: a = a * np.exp(-(r / hi) ** 2)
    a[0, 0] = 0
    g = np.real(np.fft.ifft2(f * a))
    g = (g - g.mean()) / (g.std() + 1e-9)
    return np.clip(g * .2 + .5, 0, 1)

def blur(a, s):
    k = np.fft.fftfreq(a.shape[0]); l = np.fft.fftfreq(a.shape[1])
    g = np.exp(-2 * (np.pi * s) ** 2 * (k[:, None] ** 2 + l[None] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * g))

def col(c): return np.array([int(c[i:i + 2], 16) for i in (1, 3, 5)], float) / 255
def mix(a, b, t):
    a = col(a) if isinstance(a, str) else a; b = col(b) if isinstance(b, str) else b
    return a + (b - a) * t[..., None]
def ramp(t, *cs):
    cs = [col(c) for c in cs]; x = np.clip(t, 0, 1) * (len(cs) - 1); i = np.minimum(x.astype(int), len(cs) - 2)
    C = np.array(cs); return C[i] + (C[i + 1] - C[i]) * (x - i)[..., None]
def save(name, c, q=84):
    Image.fromarray((np.clip(c, 0, 1) * 255).astype('uint8')).save(f'{OUT}/{name}.webp', quality=q, method=6)
def normal(name, h, s=2.0):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s * h.shape[0] / 256; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s * h.shape[0] / 256
    n = np.dstack([-dx, dy, np.ones_like(h)]); n /= np.linalg.norm(n, axis=2, keepdims=True)
    save(name + '_n', n * .5 + .5, 88)
def grid(n, nx, ny, gap, off=0):
    """returns (edge 0..1 [1=inside tile], cell id, u, v) ; off = running-bond shift"""
    y, x = np.mgrid[0:n, 0:n] / n
    r = np.floor(y * ny); xx = x * nx + (r % 2) * off; c = np.floor(xx) % nx
    u = xx % 1; v = (y * ny) % 1
    d = np.minimum(np.minimum(u, 1 - u) / nx, np.minimum(v, 1 - v) / ny) * n
    return np.clip((d - gap / 2) / 1.5, 0, 1), (r * 97 + c).astype(int), u, v, d
def cellrand(i, k=0): 
    t = np.random.default_rng(100 + k).random(20000); return t[i % 20000]

@tex
def plaster():
    n = 512; h = noise(n, 1.1, 6); b = noise(n, 2, 1)
    save('plaster', mix('#eee9dd', '#fbf8f0', h * .35 + b * .65)); normal('plaster', h, .5)
@tex
def wallpaint():
    n = 512; h = noise(n, .7, 20); b = noise(n, 2, 1)
    save('wallpaint', mix('#f1f0ea', '#fcfbf7', h * .3 + b * .7)); normal('wallpaint', h, .25)
@tex
def stone():
    n = 1024; e, i, u, v, d = grid(n, 2, 4, 9, .5); g = noise(n, 1.2, 3); f = noise(n, .6, 40)
    r = cellrand(i); c = ramp(r * .45 + g * .4 + f * .15, '#a5805c', '#c39c74', '#d9b892', '#cba983')
    bev = np.clip(d / 14, 0, 1) ** .6
    save('stone', mix(c * .55, c, e)); normal('stone', bev * 1.3 + g * .25 + f * .12, 1.6)
@tex
def terrazzo():
    n = 1024; c = mix('#d9d5ca', '#e9e6dc', noise(n, 1.5, 2)); im = Image.fromarray((c * 255).astype('uint8')); dr = ImageDraw.Draw(im)
    pal = ['#8c8577', '#b9a98c', '#f7f5ee', '#6d6a63', '#c9b9a0', '#a7a094', '#ffffff', '#94765a', '#54524d']
    for _ in range(9000):
        x, y = rng.random(2) * n; s = rng.gamma(2.2, 1.5) + 1; k = rng.integers(4, 7); a = np.sort(rng.random(k)) * 6.283; rr = s * (.6 + .6 * rng.random(k))
        cc = pal[rng.integers(len(pal))]
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                if -20 < x + ox < n + 20 and -20 < y + oy < n + 20: dr.polygon([(x + ox + rr[j] * np.cos(a[j]), y + oy + rr[j] * np.sin(a[j])) for j in range(k)], fill=cc)
    for p in (0, n // 2):
        for q in range(-2, 3):
            z = (p + q) % n; cc = '#b9a265' if abs(q) < 2 else '#8f8468'; dr.line([(z, 0), (z, n)], fill=cc); dr.line([(0, z), (n, z)], fill=cc)
    save('terrazzo', np.asarray(im) / 255., 82)
@tex
def granito():
    n = 1024; e, i, *_ , d = grid(n, 2, 2, 4); g = noise(n, 1.7, 2); f = noise(n, .5, 60); ve = np.exp(-np.abs(noise(n, 1.9, 2) - .5) * 60)
    c = mix('#dcd6ca', '#f1ede4', g * .6 + f * .2 + cellrand(i) * .2); c = mix(c, '#b7ab98', ve * .3)
    save('granito', mix('#a69f92', c, e)); normal('granito', e, .5)
@tex
def woodfloor():
    n = 1024; e, i, u, v, d = grid(n, 2, 10, 2, .5); a = noise(n, 1.3, 2, None, 1, .07); f = noise(n, .8, 10, None, 1, .04)
    c = ramp(a * .5 + f * .15 + cellrand(i) * .35, '#8d6036', '#b07f4c', '#c99a65', '#b98751')
    save('woodfloor', mix(c * .5, c, e * .8 + .2)); normal('woodfloor', e * .6 + f * .15, .6)
@tex
def maple():
    n = 1024; e, i, u, v, d = grid(n, 2, 16, 1.2, .5); a = noise(n, 1.3, 2, None, 1, .06); f = noise(n, .8, 10, None, 1, .03)
    c = ramp(a * .4 + f * .2 + cellrand(i) * .4, '#cf9f62', '#deb47a', '#e9c692', '#d9ab6e')
    save('maple', mix(c * .7, c, e))
@tex
def laminate():
    n = 512; a = noise(n, 1.4, 2, None, 1, .08); f = noise(n, .7, 12, None, 1, .03)
    save('laminate', ramp(a * .6 + f * .4, '#c9995f', '#dcb27a', '#ebc996'))
@tex
def darkwood():
    n = 512; a = noise(n, 1.5, 2, None, 1, .09); f = noise(n, .7, 12, None, 1, .03)
    save('darkwood', ramp(a * .6 + f * .4, '#4a2814', '#6f4022', '#8c5631')); normal('darkwood', f, .3)
def _roof(name, pal, gapc):
    n = 1024; nx, ny = 10, 8; y, x = np.mgrid[0:n, 0:n] / n; r = np.floor(y * ny); v = (y * ny) % 1; u = (x * nx) % 1
    i = (r * 97 + np.floor(x * nx)).astype(int); g = noise(n, 1.3, 3)
    w = .5 - .5 * np.cos(u * 2 * np.pi); h = w * .9 + v * .8; c = ramp(cellrand(i) * .55 + g * .45, *pal)
    sh = np.clip(v / .12, .0, 1); c = c * (.55 + .45 * sh)[..., None] * (.72 + .28 * w)[..., None]
    c = mix(c, gapc, np.clip((noise(n, 1.6, 3) - .62) * 3, 0, .35)); save(name, c); return h
@tex
def rooforange(): normal('roof', _roof('rooforange', ['#a04a2a', '#c0613a', '#d27a4d', '#b5573a'], '#6d4a3a'), 1.5)
@tex
def roofnavy(): _roof('roofnavy', ['#26355a', '#314470', '#3f5483', '#2c3d66'], '#20283c')
@tex
def concrete():
    n = 1024; h = noise(n, 1.3, 2); f = noise(n, .5, 40); st = noise(n, 2, 1)
    save('concrete', ramp(h * .4 + f * .2 + st * .4, '#9b978d', '#b9b4a8', '#cfcabd')); normal('concrete', h * .5 + f * .5, .6)
@tex
def asphalt():
    n = 1024; f = noise(n, .15, 60); h = noise(n, 1.8, 2)
    save('asphalt', ramp(f * .65 + h * .35, '#4f5053', '#6d6e70', '#8f8f8e')); normal('asphalt', f, 1.0)
@tex
def pavers():
    n = 1024; e, i, *_ , d = grid(n, 4, 8, 5, .5); g = noise(n, .7, 20); s = noise(n, 1.9, 2)
    c = ramp(cellrand(i) * .5 + g * .25 + s * .25, '#b3a792', '#cabfa9', '#d9cfbb'); save('pavers', mix('#8b8271', c, e)); normal('pavers', np.clip(d / 8, 0, 1) * .8 + g * .2, 1)
@tex
def redpave():
    n = 1024; e, i, *_ , d = grid(n, 8, 16, 5, .5); g = noise(n, .7, 20); s = noise(n, 1.9, 2)
    c = ramp(cellrand(i) * .5 + g * .25 + s * .25, '#96564a', '#b26d5f', '#c58475'); save('redpave', mix('#7b6a60', c, e)); normal('redpave', np.clip(d / 8, 0, 1) * .8 + g * .2, 1)
@tex
def brick():
    n = 1024; e, i, *_ , d = grid(n, 4, 12, 9, .5); g = noise(n, .7, 20); s = noise(n, 1.9, 2)
    c = ramp(cellrand(i) * .6 + g * .25 + s * .15, '#8c4c34', '#a8613f', '#bd7a55', '#9d5a42'); save('brick', mix('#c6bba8', c, e)); normal('brick', np.clip(d / 9, 0, 1) * .8 + g * .25, 1.3)
def _grass(n, count, pal, L):
    im = Image.new('RGB', (n, n), pal[0]); hi = Image.new('L', (n, n), 40); d1 = ImageDraw.Draw(im); d2 = ImageDraw.Draw(hi); C = np.array([col(p) for p in pal]); 
    for k in range(count):
        x, y = rng.random(2) * n; a = rng.random() * 6.283; l = L * (.5 + rng.random()); dx, dy = np.cos(a) * l, np.sin(a) * l; t = k / count
        c = C[rng.integers(len(C))] * (.45 + .6 * t) * (.9 + .2 * rng.random()); c = tuple(int(min(1, z) * 255) for z in c)
        for ox in (-n, 0, n) if x < L * 2 or x > n - L * 2 else (0,):
            for oy in (-n, 0, n) if y < L * 2 or y > n - L * 2 else (0,):
                d1.line([(x + ox, y + oy), (x + ox + dx, y + oy + dy)], fill=c, width=2); d2.line([(x + ox, y + oy), (x + ox + dx, y + oy + dy)], fill=int(60 + 190 * t), width=2)
    return np.asarray(im) / 255., np.asarray(hi) / 255.
@tex
def grass():
    c, h = _grass(1024, 60000, ['#4f6f2a', '#6a8c38', '#7fa145', '#8c9a4c', '#597d31'], 11); p = noise(1024, 2, 2); c = mix(c, c * col('#d8c890') * 1.15, p * .7); save('grass', c, 80); normal('grass', blur(h, .8), 1.2)
@tex
def turf():
    c, h = _grass(1024, 70000, ['#2f6a2b', '#3d7d33', '#4b8f3c', '#35742f'], 7); save('turf', c, 80); normal('turf', blur(h, .8), .9)
@tex
def rubber():
    n = 1024; f = noise(n, .2, 70); h = noise(n, 1.8, 2); save('rubber', ramp(f * .6 + h * .4, '#9c4134', '#b9503f', '#cf6a55')); normal('rubber', f, .8)
@tex
def acrylic():
    n = 512; f = noise(n, .2, 50); h = noise(n, 1.9, 1); save('acrylic', mix('#dcdcdc', '#ffffff', f * .5 + h * .5)); normal('acrylic', f, .4)
@tex
def pooltile():
    n = 512; e, i, *_ , d = grid(n, 8, 8, 4); c = ramp(cellrand(i), '#3fa9cf', '#5cc0e0', '#78d0ea', '#52b5d8'); save('pooltile', mix('#d9f2f8', c, e)); normal('pooltile', e, .5)
@tex
def water(): normal('water', blur(noise(512, 1.5, 3, 40), 1), 3)
@tex
def ceiltile():
    n = 1024; e, i, u, v, d = grid(n, 2, 2, 10); f = noise(n, .2, 60); ho = (f < .24).astype(float); ho = blur(ho, .7)
    c = mix('#f4f3ee', '#fdfdfa', f); c = mix(c, '#bdbab2', ho * .7); c = mix('#d5d4cf', c, e); save('ceiltile', c); normal('ceiltile', np.clip(d / 10, 0, 1) - ho * .2, .8)
@tex
def walltile():
    n = 512; e, i, *_ , d = grid(n, 4, 4, 5); c = ramp(cellrand(i) * .7 + noise(n, 1.8, 1) * .3, '#e6eef0', '#f3f8f9', '#fbfefe'); save('walltile', mix('#b6bdbf', c, e)); normal('walltile', np.clip(d / 7, 0, 1), .8)
@tex
def wcfloor():
    n = 512; e, i, *_ , d = grid(n, 4, 4, 5); g = noise(n, .6, 20); c = ramp(cellrand(i) * .5 + g * .5, '#7d8a90', '#95a2a7', '#a9b4b7'); save('wcfloor', mix('#5d6669', c, e)); normal('wcfloor', np.clip(d / 6, 0, 1) + g * .15, .8)
@tex
def carpet():
    n = 512; f = noise(n, .1, 60); e, i, u, v, d = grid(n, 2, 2, 1); s = np.where(i % 2 == 0, u, v); h = f * .7 + .3 * (np.sin(s * 120) * .5 + .5)
    save('carpet', ramp(h, '#2f4263', '#3f5579', '#546b90')); normal('carpet', h, 1)
@tex
def fabric():
    n = 512; y, x = np.mgrid[0:n, 0:n]; w = (np.sin(x * 2 * np.pi / 8) * np.sin(y * 2 * np.pi / 8)) * .5 + .5; f = noise(n, .5, 20); save('fabric', mix('#c9c9c9', '#ffffff', w * .5 + f * .5)); normal('fabric', w, .6)
@tex
def chalkboard():
    n = 1024; h = noise(n, 1.7, 1, None, .35, 1); f = noise(n, .9, 8, None, .1, 1); save('chalkboard', ramp(h * .6 + f * .4, '#1c4636', '#2b5b48', '#467462'))
@tex
def leaves():
    n = 512; im = Image.new('RGBA', (n, n), (70, 104, 44, 0)); d = ImageDraw.Draw(im)
    for k in range(1500):
        r = (rng.random() ** .6) * n * .43; a = rng.random() * 6.283; x, y = n / 2 + r * np.cos(a), n / 2 + r * np.sin(a); b = rng.random() * 6.283; L = 11 + 11 * rng.random(); W = L * .42; t = k / 1500
        c = ramp(np.array([[rng.random()]]), '#3d5f24', '#557d2f', '#73993d', '#8cab4c')[0, 0] * (.5 + .6 * t); c = tuple(int(min(1, z) * 255) for z in c) + (255,)
        p = [(x + np.cos(b) * L * np.cos(s) - np.sin(b) * W * np.sin(s), y + np.sin(b) * L * np.cos(s) + np.cos(b) * W * np.sin(s)) for s in np.linspace(0, 6.283, 10)]; d.polygon(p, fill=c)
        d.line([(x - np.cos(b) * L, y - np.sin(b) * L), (x + np.cos(b) * L, y + np.sin(b) * L)], fill=tuple(int(z * .75) for z in c[:3]) + (255,))
    im.save(f'{OUT}/leaves.webp', quality=86, method=6)
@tex
def frond():
    w, h = 512, 256; im = Image.new('RGBA', (w, h), (74, 106, 48, 0)); d = ImageDraw.Draw(im)
    for k in range(64):
        t = k / 64; x = 12 + t * (w - 40); L = (h * .47) * np.sin(np.pi * min(1, .18 + t * .86)) ** .6
        for s in (-1, 1):
            tip = (x + 46 + 20 * t, h / 2 + s * L); sh = .75 + .45 * rng.random(); c = tuple(int(z * sh) for z in (86, 122, 52)) + (255,); d.polygon([(x - 4, h / 2), (x + 5, h / 2), tip], fill=c)
    d.line([(0, h / 2), (w - 20, h / 2)], fill=(150, 146, 86, 255), width=6); im.save(f'{OUT}/frond.webp', quality=86, method=6)
@tex
def bark():
    n = 512; h = noise(n, 1.3, 3, None, 1, .25); f = noise(n, .7, 14, None, 1, .3); save('bark', ramp(h * .6 + f * .4, '#4b3d2e', '#6f5e4a', '#94836b')); normal('bark', h * .6 + f * .4, 2)
@tex
def palmbark():
    n = 512; y = np.mgrid[0:n, 0:n][0] / n; v = (y * 10) % 1; f = noise(n, .8, 8, None, 1, .2); save('palmbark', ramp(v * .5 + f * .5, '#6a5d4a', '#8f8069', '#aea088')); normal('palmbark', v * .5 + f * .4, 1.5)
@tex
def hedge():
    c, h = _grass(512, 1, ['#33501f'], 5); im = Image.fromarray((c * 255).astype('uint8')); d = ImageDraw.Draw(im); H = Image.new('L', (512, 512), 20); d2 = ImageDraw.Draw(H)
    for k in range(5200):
        x, y = rng.random(2) * 512; t = k / 5200; s = 4 + 5 * rng.random(); cc = ramp(np.array([[rng.random()]]), '#3a5a22', '#54782f', '#759a40')[0, 0] * (.4 + .65 * t); cc = tuple(int(min(1, z) * 255) for z in cc); a = rng.random() * 3.14
        for ox in (-512, 0, 512):
            for oy in (-512, 0, 512):
                X, Y = x + ox, y + oy
                if -12 < X < 524 and -12 < Y < 524:
                    p = [(X + np.cos(a) * s * np.cos(q) - np.sin(a) * s * .5 * np.sin(q), Y + np.sin(a) * s * np.cos(q) + np.cos(a) * s * .5 * np.sin(q)) for q in np.linspace(0, 6.283, 8)]; d.polygon(p, fill=cc); d2.polygon(p, fill=int(40 + 200 * t))
    save('hedge', np.asarray(im) / 255.); normal('hedge', np.asarray(H) / 255., 1.6)
@tex
def metalroof():
    n = 512; x = np.mgrid[0:n, 0:n][1] / n; u = (x * 4) % 1; rib = np.exp(-((u - .5) / .07) ** 2); g = noise(n, 1.8, 1, None, 1, .3); c = mix('#aeb4ba', '#cdd2d6', g); c = c * (1 - .25 * np.exp(-((u - .62) / .05) ** 2))[..., None]; save('metalroof', c); normal('metalroof', rib, 1.5)
@tex
def solar():
    n = 512; e, i, *_ , d = grid(n, 6, 10, 3); E, *_ = grid(n, 1, 1, 26); g = noise(n, 1.8, 1); c = mix('#16233f', '#243b66', g * .6 + cellrand(i) * .4); c = mix('#7c8ca6', c, e); save('solar', mix('#c9ced3', c, E))
@tex
def books():
    w = 1024; h = 256; im = Image.new('RGB', (w, h), '#241a12'); d = ImageDraw.Draw(im); pal = ['#8b2d2d', '#274b7a', '#2f6b4a', '#c9a13c', '#6b3f7a', '#d8d2c2', '#b65a2a', '#1f2f3f', '#7a8c9a', '#a83a5a', '#3c8a8a', '#e3c98a']; x = 0
    while x < w:
        t = int(rng.integers(12, 34)); H = int(rng.integers(168, 244)); c = col(pal[rng.integers(len(pal))]) * (.8 + .35 * rng.random())
        for k in range(t): s = .7 + .5 * np.sin(np.pi * (k + .5) / t); d.line([(x + k, h - H), (x + k, h)], fill=tuple(int(min(1, z * s) * 255) for z in c))
        g = (225, 200, 130) if rng.random() < .5 else (240, 240, 235); q = h - H
        d.rectangle([x + 2, q + 18, x + t - 3, q + 21], fill=g); d.rectangle([x + 2, h - 30, x + t - 3, h - 27], fill=g)
        if t > 17: d.rectangle([x + t // 2 - 3, q + 40, x + t // 2 + 2, h - 60], fill=g)
        x += t + 1
    im.save(f'{OUT}/books.webp', quality=86, method=6)
@tex
def city():
    n = 1024; c = mix('#c9c6be', '#e2dfd7', noise(n, 1.8, 2)); im = Image.fromarray((c * 255).astype('uint8')); d = ImageDraw.Draw(im); k = 8; s = n // k
    for r in range(k):
        d.rectangle([0, r * s + s - 12, n, r * s + s - 5], fill='#aaa69c')
        for q in range(k):
            x, y = q * s, r * s; b = int(40 + 60 * rng.random()); d.rectangle([x + 20, y + 24, x + s - 20, y + s - 30], fill=(b, b + 14, b + 24)); d.rectangle([x + s // 2 - 2, y + 24, x + s // 2 + 2, y + s - 30], fill='#dddad2')
            if rng.random() < .4: d.rectangle([x + 22, y + 26, x + s // 2 - 4, y + s - 32], fill='#b9ad98')
            if rng.random() < .3: d.rectangle([x + s - 50, y + s - 30, x + s - 24, y + s - 14], fill='#efefeb')
    im.save(f'{OUT}/city.webp', quality=82, method=6)
@tex
def clouds():
    w = 2048; n = noise(w, 1.75, 2); m = np.clip((n - .56) * 4.2, 0, 1); det = noise(w, 1.2, 10); m = np.clip(m * (.6 + .9 * det), 0, 1); sh = np.clip(blur(m, 12) * 1.1, 0, 1); g = .99 - sh * .2
    Image.fromarray((np.dstack([g, g + .005, g + .015, m]).clip(0, 1) * 255).astype('uint8')).resize((1024, 1024), Image.LANCZOS).save(f'{OUT}/clouds.webp', quality=80, method=6)
@tex
def steel():
    n = 512; f = noise(n, .8, 6, None, 1, .02); save('steel', mix('#b9bcc0', '#dfe2e4', f))

if __name__ == '__main__':
    for k in (sys.argv[1:] or ALL): ALL[k](); print(k)
