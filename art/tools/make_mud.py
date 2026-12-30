"""泥漬貼圖 horse/mud.png，1024 x 1024 對應 1 m 見方，四邊可接續。橫向 +x 為馬頭方向，縱向往上。
R 大小泥塊、B 細碎飛沫：數值越高越早出現，著色器以 1 - 髒污量 為門檻，髒污增加時會一塊一塊冒出來。
G 泥的厚度（邊緣 0、中央 1），用來畫深色邊與亮面。A 雲狀雜訊，用於薄泥與打散重複感。"""
import os, numpy as np
from PIL import Image
N = 1024; rng = np.random.default_rng(11); R = np.zeros((N, N)); G = np.zeros((N, N)); B = np.zeros((N, N))
def stamp(x, y, r, order, ang=0., long=1., rough=.18, into='R'):
    """不規則的一滴：半徑隨角度起伏，可往 ang 方向拉長成尾巴"""
    m = int(r * (1 + long) * 1.5) + 3; j, i = np.mgrid[-m:m + 1, -m:m + 1]; ix = int(x); iy = int(y); u = i - (x - ix); v = j - (y - iy); a = u * np.cos(ang) + v * np.sin(ang); b = -u * np.sin(ang) + v * np.cos(ang)
    t = np.clip(a / (r * long * 1.5 + 1e-6), 0, 1) if long > 1 else 0 * a; a = np.where(a > 0, a / long, a); b = b / (1 - .72 * t)      # 尾端收細
    th = np.arctan2(b, a); p = rng.uniform(0, 6.28, 4); k = 1 + rough * (np.cos(2 * th + p[0]) * .5 + np.cos(3 * th + p[1]) * .6 + np.cos(5 * th + p[2]) * .5 + np.cos(8 * th + p[3]) * .25)
    d = 1 - np.hypot(a, b) / (r * k); on = d > 0; val = (1 - order) * .92 + .08 * np.clip(d * 2, 0, 1); jj = (iy + j[on]) % N; ii = (ix + i[on]) % N
    if into == 'B': np.maximum.at(B, (jj, ii), val[on]); return
    np.maximum.at(R, (jj, ii), val[on]); np.maximum.at(G, (jj, ii), np.clip(d[on] * min(r / 4, 2.2), 0, 1))
back = np.pi - .35      # 泥從前方飛來，尾巴往後、略往上
cl = rng.uniform(0, N, (13, 2))
def place(spread):
    if rng.random() < .72: c = cl[rng.integers(len(cl))]; return (c + rng.normal(0, spread, 2)) % N
    return rng.uniform(0, N, 2)
for n in range(34):      # 大塊：主體、融在一起的小瓣、放射飛沫、往下流的泥痕
    x, y = place(120); r = rng.uniform(9, 23) * (1 if n % 3 else 1.3); o = (n + .6) / 34 * .9; a = back + rng.normal(0, .5); stamp(x, y, r, o, a, rng.uniform(1.1, 1.9), .13)
    for _ in range(rng.integers(2, 5)): q = rng.uniform(0, 6.28); stamp(x + np.cos(q) * r * .8, y + np.sin(q) * r * .8, r * rng.uniform(.40, .75), o, q, rng.uniform(1, 1.5), .10)
    for _ in range(rng.integers(5, 13)): q = a + rng.normal(0, .75); d = r * rng.uniform(1.6, 4.6); stamp(x + np.cos(q) * d, y + np.sin(q) * d, rng.uniform(1.3, 5.0) * (1.25 - d / r / 6), o + rng.uniform(0, .08), q, rng.uniform(1, 2.4), .08)
    if rng.random() < .5: w = r * .22; l = r * rng.uniform(1.2, 2.6); [stamp(x + rng.normal(0, .5), y - r * .5 - l * t, w * (1.15 - .4 * t if t < .9 else 1.35), o + .04, 0, 1, .06) for t in np.linspace(0, 1, 12)]
for n in range(190): x, y = place(95); stamp(x, y, rng.gamma(2.2, 1.7) + 1.8, rng.random() ** .8, back + rng.normal(0, .6), rng.uniform(1, 2.6), .10)
for n in range(1500): x, y = place(80); stamp(x, y, rng.uniform(.8, 2.4), rng.random() ** .7, back + rng.normal(0, .5), rng.uniform(1, 2.6), .1, 'B')
def cloud(f):
    g = rng.random((f, f)); x = np.arange(N) / N * f; i = x.astype(int); t = x - i; t = t * t * (3 - 2 * t); s = lambda a, b: g[np.ix_((i + a) % f, (i + b) % f)]; ty = t[:, None]; return (s(0, 0) * (1 - ty) + s(1, 0) * ty) * (1 - t) + (s(0, 1) * (1 - ty) + s(1, 1) * ty) * t
A = cloud(5) * .45 + cloud(13) * .28 + cloud(37) * .17 + cloud(110) * .10; A = (A - A.min()) / (A.max() - A.min())
im = np.stack([R, G, B, A], -1)[::-1]; Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype('u1'), 'RGBA').save(os.path.dirname(os.path.abspath(__file__)) + '/../horse/mud.png'); print('覆蓋', [(R > 1 - d).mean().round(3) for d in (.25, .5, .75, 1)], (B > .02).mean().round(3))
