"""รวมแสงธรรมชาติกับแสงหลอดไฟ แล้วบีบเป็นเทคเจอร์ 8 บิต: bake_tone.py light.raw inst.raw"""
import sys, numpy as np
from PIL import Image
W = H = 4096; K_LAMP = .8; MID = .62
def tone(s, l):  # กลางแจ้งโล่ง ~1, กลางห้องเปิดไฟ ~.6, ซอกมืด ~.2
    e = np.maximum(s, 0) + K_LAMP * np.maximum(l, 0)
    return np.clip(.10 + .95 * (1 - np.exp(-1.9 * e ** .8)) / (1 - np.exp(-1.9)), 0, 1)
a = np.fromfile(sys.argv[1], 'f4').reshape(H, W, 2); v = tone(a[..., 0], a[..., 1]); v[a[..., 0] < 0] = MID
v[:16] = MID; v[:10, 8:20] = tone(1.05, 0)
i = np.fromfile(sys.argv[2], 'f4').reshape(-1, 2); g = tone(i[:, 0] * 1.15, i[:, 1] * 1.5) / MID; g = np.where(i[:, 0] < 0, .9, np.clip(g, .62, 1.5))
print('หลอดไฟ/ฟ้า พื้นนอก %.2f  ของ %.2f' % (np.median(a[16:1036, :1760, 0]), np.median(g)), np.percentile(i[:, 0], [10, 50, 90]), np.percentile(i[:, 1], [10, 50, 90]))
Image.fromarray((v * 255 + np.random.default_rng(1).random(v.shape)).clip(0, 255).astype('u1')).convert('RGB').save('tex/light.webp', quality=88, method=4)
(g * 128).clip(0, 255).round().astype('u1').tofile('tools/build/light_inst.bin')
