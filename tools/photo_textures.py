"""แทนเทคเจอร์หลักด้วยภาพถ่ายจริงจาก Poly Haven (CC0) ปรับสีให้เข้ากับโรงเรียน
python tools/photo_textures.py [โฟลเดอร์แคช]   (pip install numpy pillow scipy)  รันหลัง gen_textures.py"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "tex"); CACHE = sys.argv[1] if len(sys.argv) > 1 else "/tmp/polyhaven"; os.makedirs(CACHE, exist_ok=True)
URL = "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{0}/{0}_{1}_1k.jpg"
# ชื่อในเกม: (ชื่อที่ Poly Haven, ขนาด, สีเฉลี่ย, ความต่างสว่าง, ความหลากสี, ลบรอยด่างกว้าง, ความแรง normal, หมุน)
T = {
 "plaster": ("plastered_wall", 1024, "#e4ddd0", .8, .3, .8, 1, 0), "wallpaint": ("painted_plaster_wall", 1024, "#f8f6ef", .45, .2, .9, .6, 0),
 "stone": ("sandstone_blocks_05", 1024, "#c9ab84", .9, .8, .3, 1, 0), "brick": ("red_brick_03", 1024, "#a8694f", .9, .9, .3, 1, 0),
 "woodfloor": ("laminate_floor_03", 1024, "#a9794b", 1, 1, .5, .6, 0), "laminate": ("oak_veneer_01", 1024, "#d9b17c", .9, .9, .5, 0, 90), "darkwood": ("dark_wood", 1024, "#70432a", .8, .7, .4, .6, 90),
 "rooforange": ("clay_roof_tiles_03", 1024, "#86452f", 1, .9, .4, 0, 0), "roofnavy": ("clay_roof_tiles_03", 1024, "#262f49", 1, .1, .4, 0, 0), "roof": ("clay_roof_tiles_03", 1024, None, 1, 1, 0, 1, 0),
 "concrete": ("concrete_floor_02", 1024, "#a39e93", .55, .4, .5, .8, 0), "asphalt": ("asphalt_04", 1024, "#616265", 1.3, .4, .5, 1, 0),
 "pavers": ("concrete_pavement", 1024, "#aaa08f", 1, .6, .3, 1, 0), "redpave": ("pavement_03", 1024, "#8c5348", .9, .5, .3, 1, 0),
 "grass": ("leafy_grass", 1024, "#5f7037", 1, .6, .7, 1, 0), "turf": ("sparse_grass", 1024, "#2f5d2a", .7, .2, .9, .7, 0), "rubber": ("rubberized_track", 1024, "#8d3f36", 1.6, .5, .8, 1, 0),
 "bark": ("bark_brown_01", 1024, "#75624c", .9, .5, .5, 1, 0), "palmbark": ("palm_tree_bark", 1024, "#8d7f69", .8, .5, .5, 1, 0), "fabric": ("rough_linen", 512, None, 1.4, 0, .9, 1, 0), "metalroof": ("corrugated_iron", 1024, "#c6cacd", .8, .2, .8, 1, 0),
}
def get(a):
    p = f"{CACHE}/{a[0]}_{a[1]}.jpg"
    if not os.path.exists(p): subprocess.run(["curl", "-sfL", "-o", p, URL.format(*a)], check=True)
    return p
def run(k):
    src, n, tone, con, hue, flat, ns, rot = T[k]
    if k != "roof":
        old = np.asarray(Image.open(f"{OUT}/{k}.webp").convert("RGB"), float) / 255; t = old.mean((0, 1)) if tone is None else np.array([int(tone[i:i + 2], 16) for i in (1, 3, 5)]) / 255
        im = np.asarray(Image.open(get((src, "diff"))).convert("RGB").rotate(rot).resize((n, n), 3), float) / 255 + .02; lum = im @ [.3, .59, .11]
        low = gaussian_filter(lum, n / 9, mode="wrap"); r = lum / lum.mean() / (low / low.mean()) ** flat; tint = im / lum[..., None]; tint /= tint.mean((0, 1))
        c = t * (r ** con)[..., None] * tint ** hue; c *= t.mean() / c.mean(); Image.fromarray((np.clip(c, 0, 1) * 255).astype("uint8")).save(f"{OUT}/{k}.webp", quality=84, method=6)
    if ns:
        v = np.asarray(Image.open(get((src, "nor_gl"))).convert("RGB").resize((n, n), 3), float) / 127.5 - 1; v[..., :2] *= ns
        if rot == 90: v = np.rot90(v); v = np.stack([-v[..., 1], v[..., 0], v[..., 2]], -1)
        v /= np.linalg.norm(v, axis=2, keepdims=True); Image.fromarray(((v * .5 + .5) * 255).astype("uint8")).save(f"{OUT}/{k}_n.webp", quality=86, method=6)
    return k
if __name__ == "__main__":
    with ThreadPoolExecutor(4) as ex: print(*ex.map(run, T))
