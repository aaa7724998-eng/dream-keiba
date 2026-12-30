"""騎師臉部的手繪影形 horse/face_shade.png，256 x 256，左右 ±8.5 cm、上下 -9 到 +8 cm（原點同臉的 UV）。
每個關鍵角度各畫一張影子的形狀，再依到兩張邊界的距離內插，光線轉動時影子就在這些形狀之間連續變化。
R 光從畫面右側（+x）繞過來時，轉到幾度這一點才變暗，0 到 255 = 0 到 180 度；光在左側時左右翻轉取樣。
G 光線仰角的正弦超過多少時這一點變暗：鼻底、下唇下方、下顎邊緣。"""
import os, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter
from scipy.interpolate import PchipInterpolator
S = 1024; C = S / 17.0      # 每公分的像素
px = lambda pts: [((x + 8.5) * C, (8 - y) * C) for x, y in pts]
def poly(*shapes):
    im = Image.new('L', (S, S)); d = ImageDraw.Draw(im)
    for s in shapes: d.polygon(px(s), fill=255)
    return gaussian_filter(np.asarray(im) / 255., .10 * C) > .5      # 轉角磨圓
Y = [-9, -8.35, -6.8, -5.25, -4.0, -2.4, -.6, 1.0, 3.2, 4.5, 8]
yy = 8 - (np.arange(S) + .5) / C; xx = (np.arange(S) + .5) / C - 8.5
def side(*x): return xx[None] > PchipInterpolator(Y, x)(yy)[:, None]      # 分界線以右受光，x 由下巴往額頭
none = np.zeros((S, S), bool)
# 角度, 分界線, 鼻子的影子, 影子裡仍受光的三角
KEYS = [
    (18, side(*[-8.6] * 11), none, none),
    (28, side(-2.6, -2.6, -4.9, -6.0, -6.4, -7.0, -7.4, -7.5, -7.4, -7.5, -7.6), poly([(-.42, -1.3), (-.75, -2.35), (-.40, -2.45)]), none),
    (42, side(-1.6, -1.7, -3.7, -4.7, -5.2, -5.9, -6.7, -7.0, -6.6, -6.8, -7.0), poly([(-.25, .2), (-1.05, -2.25), (-.90, -2.60), (-.15, -2.65)]), none),
    (60, side(-.8, -.9, -2.2, -2.9, -3.5, -4.7, -5.9, -6.1, -5.0, -5.2, -5.6), poly([(-.30, 2.2), (-.55, .3), (-1.70, -2.6), (-1.35, -3.0), (-.10, -2.75)]), none),
    (75, side(-.3, -.3, -.9, -1.25, -1.2, -.45, -.45, -.65, -1.6, -2.4, -3.0), none, poly([(-5.7, -.75), (-1.9, -.95), (-2.3, -2.3), (-3.3, -4.2), (-4.6, -2.9)])),
    (90, side(.15, .15, .20, .05, .35, -.25, -.15, -.25, .35, -.1, -.5), none, none),
    (112, side(1.5, 1.5, 2.5, 3.0, 3.6, 3.1, 2.3, 2.8, 3.4, 2.8, 2.5), none, none),
    (138, side(2.4, 2.4, 4.0, 4.9, 5.4, 5.4, 5.3, 6.0, 6.2, 5.9, 5.8), none, none),
    (165, side(*[8.6] * 11), none, none)]
def blend(levels, masks):      # masks：受光處，逐張縮小
    T = np.full((S, S), float(levels[-1])); m = masks[0]; T[~m] = levels[0]
    for a, b, n in zip(levels, levels[1:], masks[1:]):
        n = n & m; k = m & ~n; far = lambda q: edt(q) if (~q).any() else np.full(q.shape, 2. * C); d0 = np.minimum(far(m), 2. * C); d1 = np.minimum(far(~n), 2. * C); T[k] = (a + (b - a) * d0 / (d0 + d1))[k]; m = n
    T[m] = levels[-1]; return T
R = blend([k[0] for k in KEYS], [(s & ~n) | t for _, s, n, t in KEYS]) / 180.
fan = lambda w, y0, y1, w2: poly([(-w, y0), (w, y0), (w2, y1), (-w2, y1)])
lip = lambda w, h: (xx[None] / w) ** 2 + ((yy[:, None] + 6.15) / h) ** 2 < 1
jaw = PchipInterpolator([0, 1.6, 3.2, 4.8, 6.2, 7.2, 8.5], [-8.05, -7.70, -6.75, -5.35, -3.8, -2.0, 0.])(np.abs(xx))[None]
top = [(.40, none), (.60, fan(.40, -2.50, -2.72, .20) | lip(.5, .07)), (.82, fan(.62, -2.45, -2.98, .22) | lip(.72, .10) | (yy[:, None] < jaw - .35)), (1.0, fan(.80, -2.40, -3.40, .20) | lip(.95, .15) | (yy[:, None] < jaw + .35))]
G = blend([a for a, _ in top] + [1.2], [~m for _, m in top] + [none]); G[G > 1.] = 1.2; G = np.clip(G / 1.2, 0, 1)
im = np.stack([R, G, G * 0], -1).reshape(256, 4, 256, 4, 3).mean((1, 3)); Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype('u1')).save(os.path.dirname(os.path.abspath(__file__)) + '/../horse/face_shade.png')
