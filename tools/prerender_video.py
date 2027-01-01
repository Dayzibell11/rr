"""รวมเฟรมหลักจาก tools/prerender.py เป็นวิดีโอ: เติมเฟรมระหว่างกลาง ใส่ชื่อฉาก เฟดเข้าออก
   python tools/prerender_video.py cams.json โฟลเดอร์เฟรมหลัก geom.bin ตัวเติมเฟรม ออก.mp4 [ช็อต,..]
   ตัวเติมเฟรม = g++ -O3 -march=native -ffast-math -std=c++17 tools/prerender_fill.cpp -o prerender_fill -lembree4 -lpthread   (ต้องมี ffmpeg, pillow)"""
import glob, json, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFont
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); cams, keys, geom, fill, mp4 = sys.argv[1:6]; J = json.load(open(cams))
sel = list(map(int, sys.argv[6].split(","))) if len(sys.argv) > 6 else range(len(J["shots"])); ff = None; FADE = 7
for si in sel:
    with tempfile.TemporaryDirectory(dir=os.path.dirname(os.path.abspath(mp4))) as t:
        K = sorted(glob.glob(os.path.join(keys, "s%02d_????.jpg" % si))); W, H = Image.open(K[0]).size
        for k in K: Image.open(k).save(os.path.join(t, os.path.basename(k)[:-3] + "ppm"))
        o = os.path.join(t, "o"); os.mkdir(o)
        if len(K) == len(J["shots"][si]["frames"]): o = t   # ยิงรังสีครบทุกเฟรมแล้ว ไม่ต้องเติม
        else: subprocess.run([fill, geom, t, o, str(si), str(W), str(H)], check=True)
        if ff is None: ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(J["fps"]), "-i", "-", "-c:v", "libx264", "-preset", "slow", "-crf", "21", "-pix_fmt", "yuv420p", "-movflags", "+faststart", mp4], stdin=subprocess.PIPE)
        cap = Image.new("RGBA", (W, H)); u = H / 720; ImageDraw.Draw(cap).text((48 * u, 628 * u), J["shots"][si]["name"], font=ImageFont.truetype(os.path.join(here, "fonts", "Kanit-SemiBold.ttf"), int(40 * u)), fill="white", stroke_width=int(5 * u), stroke_fill=(0, 0, 0, 200))
        n = len(J["shots"][si]["frames"])
        for f in range(n):
            im = Image.open(os.path.join(o, "s%02d_%04d.ppm" % (si, f))); im.paste(cap, (0, 0), cap); k = min(1, (f + 1) / FADE, (n - f) / FADE)
            ff.stdin.write((np.asarray(im) * np.float32(k)).astype("u1").tobytes())
ff.stdin.close(); ff.wait(); print(mp4, round(os.path.getsize(mp4) / 1e6, 1), "MB")
