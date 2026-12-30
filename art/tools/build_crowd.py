"""路人：12 種年齡與身材，各兩款髮型與配件（合計 24 種長相）。
輸出 course/crowd.glb（網格 H0..H11 近看用、L0..L11 群眾用）、crowd_types.gdshaderinc（關節表）、
crowd_a.png / crowd_b.png（遠處圖卡：同一批模型烘出 4 個姿勢 × 4 個角度，存成各色塊的比重，衣服與髮色由著色器決定）。"""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import json, struct, numpy as np
from glb import Glb, f4
OUT = HERE + '/../course/'
# 部位：0 上衣 1 袖/手臂 2 下身 3 鞋 4 膚 5 臉 6 髮 7 帽 8 配件 9 手機 10 傘面 11 傘柄 12 白 13 裙/洋裝
# h 身高 heads 頭身 sw 肩寬 ch 胸厚 wa 腰 hip 臀 belly 肚 leg 腿長比 stoop 駝背 slv 袖長 pan 褲長 skirt (裙長比, 外擴) hair/hat 兩款
T = [
 dict(n='青年男', h=1.74, heads=6.5, sw=.205, ch=.105, wa=.135, hip=.145, belly=0, leg=.475, stoop=0, slv=.95, pan=.97, hair=('short', 'mop'), hat=(None, None), extra=('hood', None), jaw=1.),
 dict(n='青年女', h=1.61, heads=6.3, sw=.165, ch=.092, wa=.108, hip=.145, belly=0, leg=.475, stoop=0, slv=.45, pan=0., skirt=(.36, .13), hair=('long', 'bob'), hat=(None, None), extra=('bag', None), jaw=.93),
 dict(n='上班族', h=1.73, heads=6.6, sw=.208, ch=.108, wa=.150, hip=.148, belly=.01, leg=.475, stoop=0, slv=.97, pan=1., hair=('part', 'short'), hat=(None, None), extra=(None, 'case'), jaw=1.02),
 dict(n='學生女', h=1.57, heads=6.1, sw=.168, ch=.092, wa=.115, hip=.145, belly=0, leg=.47, stoop=0, slv=.97, pan=.92, hair=('pony', 'bun'), hat=(None, None), extra=(None, 'pack'), jaw=.95),
 dict(n='中年男', h=1.68, heads=6.2, sw=.212, ch=.120, wa=.178, hip=.165, belly=.065, leg=.46, stoop=.01, slv=.42, pan=.97, hair=('short', 'thin'), hat=('cap', None), extra=(None, None), jaw=1.08),
 dict(n='中年女', h=1.56, heads=6.0, sw=.180, ch=.110, wa=.150, hip=.172, belly=.03, leg=.455, stoop=.01, slv=.80, pan=.80, hair=('perm', 'lowbun'), hat=(None, 'sun'), extra=('bag', None), jaw=1.02),
 dict(n='老先生', h=1.60, heads=5.9, sw=.186, ch=.105, wa=.155, hip=.150, belly=.03, leg=.45, stoop=.085, slv=.96, pan=.96, hair=('bald', 'white'), hat=(None, 'flat'), extra=('vest', 'vest'), jaw=1.02),
 dict(n='老太太', h=1.47, heads=5.6, sw=.165, ch=.105, wa=.150, hip=.168, belly=.03, leg=.44, stoop=.095, slv=.93, pan=0., skirt=(.62, .07), hair=('perm', 'topbun'), hat=(None, None), extra=('shawl', 'shawl'), jaw=1.04),
 dict(n='男童', h=1.22, heads=4.9, sw=.135, ch=.082, wa=.108, hip=.108, belly=.012, leg=.43, stoop=0, slv=.42, pan=.46, hair=('spiky', 'mush'), hat=('cap', None), extra=(None, 'pack'), jaw=1.),
 dict(n='女童', h=1.14, heads=4.7, sw=.122, ch=.078, wa=.098, hip=.105, belly=.012, leg=.42, stoop=0, slv=.38, pan=0., skirt=(.50, .13), hair=('twin', 'bob'), hat=(None, None), extra=(None, None), jaw=1.),
 dict(n='高個', h=1.86, heads=7.1, sw=.208, ch=.100, wa=.128, hip=.138, belly=0, leg=.49, stoop=.02, slv=.97, pan=.98, hair=('mid', 'short'), hat=(None, 'bucket'), extra=('hood', None), jaw=.97),
 dict(n='壯碩男', h=1.72, heads=6.0, sw=.235, ch=.145, wa=.225, hip=.200, belly=.085, leg=.45, stoop=0, slv=.42, pan=.55, hair=('crew', 'short'), hat=(None, 'cap'), extra=('towel', None), jaw=1.18),
]
def ell(a, x, f, b, p=2.2):
    s, c = np.sin(a), np.cos(a); return np.stack([np.sign(s) * np.abs(s) ** (2 / p) * x, np.sign(c) * np.abs(c) ** (2 / p) * np.where(c > 0, f, b)], -1)
class M:
    def __init__(s): s.V, s.N, s.F, s.uv, s.uv2, s.col, s.k = [], [], [], [], [], [], 0
    def add(s, V, F, part, uv, limb=0, t=0., var=0, ao=1., seam=None, face_out=None):
        V = np.asarray(V, float); F = np.asarray(F, int); n = len(V)
        A = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); F = F[A > 1e-10]
        c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); o = face_out if face_out is not None else V.mean(0)
        if np.ndim(o) == 1: o = np.tile(o, (n, 1))
        d = (V[F].mean(1) - o[F].mean(1)); bad = (c * d).sum(1) < 0; F[bad] = F[bad][:, [0, 2, 1]]; c[bad] *= -1
        key = np.unique(np.round(V, 5), axis=0, return_inverse=True)[1].ravel(); G = np.zeros((key.max() + 1, 3))
        for q in range(3): np.add.at(G, key[F[:, q]], c)
        N = G[key]; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        f = lambda x: np.broadcast_to(np.asarray(x, float), (n,))
        s.V.append(V); s.N.append(N); s.F.append(F + s.k); s.uv.append(np.asarray(uv, float)); s.uv2.append(np.stack([f(limb), f(t)], 1))
        s.col.append(np.stack([f(part) / 25.5, f(var) / 4, f(0), f(ao)], 1)); s.k += n
    def tube(s, rings, seg, part, uvy=None, caps=(0, 0), axis='y', p=2.2, limb=0, t=None, var=0, ao=1.):
        """rings: (中心, 左右半徑, 前, 後)"""
        a = np.linspace(-np.pi, np.pi, seg + 1); R = list(rings); y = list(uvy) if uvy is not None else [r[0][1] for r in R]; tt = list(t) if t is not None else [0.] * len(R); A = list(np.broadcast_to(ao, len(R)))
        for on, i in ((caps[0], 0), (caps[1], len(R))):
            if on: r = R[0 if i == 0 else -1]; j = 0 if i == 0 else len(R); R.insert(j, (r[0], 1e-5, 1e-5, 1e-5)); y.insert(j, y[0 if i == 0 else -1]); tt.insert(j, tt[0 if i == 0 else -1]); A.insert(j, A[0 if i == 0 else -1])
        X = []; O = []
        for c, x, f, b in R:
            e = ell(a, x, f, b, p); c = np.array(c, float); X.append(c + (np.stack([e[:, 0], 0 * a, e[:, 1]], 1) if axis == 'y' else np.stack([e[:, 0], e[:, 1], 0 * a], 1))); O.append(np.tile(c, (seg + 1, 1)))
        for q in (0, -1):      # 封口的面朝外
            O[q] = O[q] + (np.array(R[1 if q == 0 else -2][0]) - np.array(R[2 if q == 0 else -3][0] if len(R) > 2 else R[1 if q == 0 else -2][0])) * -1.0 * 0 + (O[1 if q == 0 else -2] - O[q]) * .01
        k = len(R); g = grid(k, seg + 1); s.add(np.concatenate(X), g, part, np.stack([np.tile(a / np.pi, k), np.repeat(y, seg + 1)], 1), limb, np.repeat(tt, seg + 1), var, np.repeat(A, seg + 1), face_out=mid(O, k))
    def done(s): return dict(V=np.concatenate(s.V), N=np.concatenate(s.N), F=np.concatenate(s.F), uv=np.concatenate(s.uv), uv2=np.concatenate(s.uv2), col=np.concatenate(s.col))
def mid(O, k):      # 判斷面朝外用的參考點：往管子中段縮，封口才會朝外
    C = np.array([o[0] for o in O]); c = C.mean(0); return np.concatenate([np.tile(C[i] + (c - C[i]) * .15, (len(O[i]), 1)) for i in range(k)])
def grid(r, c): i = np.arange(r - 1)[:, None] * c + np.arange(c - 1); i = i.ravel(); return np.concatenate([np.stack([i, i + 1, i + c + 1], 1), np.stack([i, i + c + 1, i + c], 1)])

def person(q, hi):
    """回傳 (網格, 關節)。hi：近看用，圈數較多"""
    m = M(); H = q['h']; hd = H / q['heads'] * 1.12; S = H / 1.70; Z = lambda a, b: a if hi else b
    chin = H - hd; sh = chin - .040 * H * (.7 + .3 * q['heads'] / 6.5); hipy = q['leg'] * H; sw = q['sw']; st = q['stoop']
    lean = lambda y: st * np.clip((y - hipy) / (sh - hipy), 0, 1.6) ** 1.4
    # ---- 軀幹
    seg = Z(18, 8); w, h, c, b = q['wa'], q['hip'], q['ch'], q['belly']; L = sh - hipy
    pr = [(-.15, h * 1.07, .112 * S + b * .4, .126 * S), (.06, h * 1.03, .104 * S + b * .9, .114 * S), (.30, w * 1.02, .088 * S + b, .090 * S), (.55, (w + sw) * .49, c * .98 + b * .55, c * .92), (.78, sw * .95, c, c * .98), (.91, sw * .97, c * .86, c * .92), (.99, sw * .72, c * .64, c * .72), (1.045, .058 * S + .01, .052 * S, .060 * S)]
    if not hi: pr = [pr[i] for i in (0, 2, 4, 5, 7)]
    dress = q['n'] == '女童'
    m.tube([((0, hipy + L * t, lean(hipy + L * t)), x, f, k) for t, x, f, k in pr], seg, 0, [t for t, *_ in pr], p=2.35, ao=[.8] + [1.] * (len(pr) - 2) + [.7])
    if 'skirt' in q:
        ln, fl = q['skirt']; y0 = hipy + .16 * L; yl = hipy - ln * hipy; ts = Z((0, .2, .5, .8, 1.), (0, .35, 1.)); n = Z(24, 10); a = np.linspace(-np.pi, np.pi, n + 1); X = []; uv = []; O = []
        for t in ts:
            r = np.interp(t, (0, .3, 1), (w * 1.05, h * 1.08, h * 1.08 + fl)); fold = 1 + (.045 * t * np.cos(a * Z(8, 5)) if fl > .1 else .015 * t * np.cos(a * 6)); e = ell(a, r, r * .86 + b * .5, r * .92, 2.1) * fold[:, None]; y = y0 + (yl - y0) * t; X.append(np.stack([e[:, 0], 0 * a + y, e[:, 1] + lean(y)], 1)); uv.append(np.stack([a / np.pi, 0 * a + t], 1)); O.append(np.tile([0, y, lean(y)], (n + 1, 1)))
        m.add(np.concatenate(X), grid(len(ts), n + 1), 13, np.concatenate(uv), 3, np.repeat(ts, n + 1), 0, .95, face_out=np.concatenate(O))
    # ---- 腿與鞋
    lx = h * .50; kn = hipy * .52; an = .075 * S; r = h * .49
    for s in (1, -1):
        ys = Z((0, .18, .36, .47, .53, .68, .84, 1.), (0, .45, .55, 1.)); rr = np.interp(ys, (0, .18, .36, .5, .68, 1.), np.array((1., 1.02, .96, .84, .80, .66)) * r)
        if 'skirt' in q: rr = rr * .80
        top = hipy + .02 * H; m.tube([((s * (lx + (.004 - .010 * t)), top + (an - top) * t, .004), k, k * 1.05, k * 1.08) for t, k in zip(ys, rr)], Z(12, 6), 2, ys, limb=2, t=ys, ao=[.6] + [.95] * (len(ys) - 1))
        fx = s * (lx - .004); u = S * (.85 + .15 * (H > 1.4)); ft = Z([(-.075, .026, .030), (-.05, .038, .045), (0, .041, .055), (.06, .044, .040), (.12, .042, .030), (.155, .026, .018)], [(-.070, .034, .036), (.02, .042, .050), (.145, .034, .020)])
        m.tube([((fx * 1.0, .010 + v * u, z * u), x * u, v * u, v * u) for z, x, v in ft], Z(10, 5), 3, [i / (len(ft) - 1) for i in range(len(ft))], (1, 1), 'z', 2.6, 2, [1.] * len(ft))
    # ---- 手臂：垂放，t 0 肩 → 1 手
    ax = sw * .95; az = lean(sh); al = .445 * H * (.92 if H < 1.3 else 1.); top = sh - .036 * H; ar = .040 * S + (sw - .165) * .14 + (w - .13) * .10
    for s in (1, -1):
        ys = Z((-.03, .03, .16, .32, .44, .50, .56, .70, .86), (-.02, .12, .44, .56, .86)); rr = np.interp(ys, (-.03, .03, .16, .5, .70, .86), np.array((.55, .95, 1.08, .86, .80, .58)) * ar); X = lambda t: (s * (ax - .012 + .030 * max(t, 0)), top - al * t, az - .004)
        m.tube([(X(t), k, k, k) for t, k in zip(ys, rr)], Z(10, 5), 1, ys, (1, 0), limb=1, t=np.clip(ys, 0, 1), ao=[.9] * len(ys))
        hs = Z([(.84, .50, .55), (.88, .62, .85), (.93, .60, 1.0), (.98, .52, .90), (1.02, .30, .5)], [(.84, .50, .60), (.92, .62, 1.0), (1.01, .40, .6)]); m.tube([(X(t), x * .040 * S, z * .042 * S, z * .042 * S) for t, x, z in hs], Z(8, 5), 4, [t for t, *_ in hs], (0, 1), limb=1, t=[1.] * len(hs))
        if hi: c0 = np.array(X(.89)); m.tube([(c0 + np.array([-.006 * s, 0, .030]) * S, .010 * S, .012 * S, .012 * S), (c0 + np.array([-.012 * s, -.026, .045]) * S, .011 * S, .012 * S, .012 * S), (c0 + np.array([-.016 * s, -.046, .046]) * S, .006 * S, .006 * S, .006 * S)], 6, 4, (.9, .95, 1.), (1, 1), limb=1, t=[1.] * 3)
    # ---- 頸與頭。頭以下巴為 0、頭頂為 1
    hz = lean(chin) + .010 * S; tilt = st * .25
    nk = .046 * S * (1 + (q['jaw'] - 1) * 1.6); m.tube([((0, sh - .015 * H, lean(sh) - .004), nk * 1.1, nk, nk * 1.15), ((0, chin + .10 * hd, hz - .02 * hd), nk * .95, nk, nk)], Z(10, 6), 4, (0, 1), ao=[.75, .45])
    kid = H < 1.3; jw = q['jaw']; ky = np.array([0, .03, .10, .20, .32, .46, .62, .78, .90, .97, 1.]); wx = np.array([.055, .125, .205 * jw, .262 * jw, .300 * (.5 + .5 * jw), .322, .325, .295, .215, .120, .001]) * (1.05 if kid else 1.); wf = np.array([.30, .345, .365, .372, .378, .385, .385, .350, .262, .150, .001]); wb = np.array([.02, .10, .20, .30, .385, .435, .450, .405, .300, .165, .001])
    hr = Z(np.array([0, .03, .10, .20, .32, .46, .62, .80, .93, 1.]), np.array([0, .10, .30, .55, .82, 1.])); a = np.linspace(-np.pi, np.pi, Z(24, 10) + 1); X = []; uv = []
    skull = lambda A, t, o=0.: np.stack([ell(A, np.interp(t, ky, wx) + o, np.interp(t, ky, wf) + o, np.interp(t, ky, wb) + o, 2.15)[..., 0], ell(A, np.interp(t, ky, wx) + o, np.interp(t, ky, wf) + o, np.interp(t, ky, wb) + o, 2.15)[..., 1]], -1)
    HP = lambda xz, t: np.stack([xz[..., 0] * hd, chin + t * hd, hz + (xz[..., 1] - .03) * hd + tilt * 0], -1)
    for t in hr: xz = skull(a, t); X.append(HP(xz, 0 * a + t)); uv.append(np.stack([np.where(np.cos(a) > -.05, xz[:, 0], np.sign(xz[:, 0]) * .6), 0 * a + t], 1))
    hc = np.array([0, chin + .5 * hd, hz]); m.add(np.concatenate(X), grid(len(hr), len(a)), 5, np.concatenate(uv), ao=.98, face_out=hc)
    if hi:      # 耳與鼻
        for s in (1, -1): m.tube([((s * .318 * hd, chin + t * hd, hz - .03 * hd), .022 * hd, k * hd, k * hd) for t, k in ((.30, .02), (.36, .045), (.46, .06), (.52, .035))], 6, 4, (0, .3, .6, 1), (1, 1))
        g = np.array([[0, .40, .372], [-.030, .315, .372], [.030, .315, .372], [0, .325, .425]]); m.add(np.stack([g[:, 0] * hd, chin + g[:, 1] * hd, hz + (g[:, 2] - .03) * hd], 1), [[0, 1, 3], [0, 3, 2], [1, 2, 3]], 4, [[0, .5]] * 4)
    # ---- 頭髮：罩在頭骨外的殼，下緣依角度變化並切成尖束
    def shell(hem, off, var, *,  top=1.0, part=6, jag=.045, hk=1., na=Z(36, 14), nt=Z(6, 4), wide=0., ph=0.):
        A = np.linspace(-np.pi, np.pi, na + 1); lo = hem(np.abs(A)) - jag * (np.arange(na + 1) % 2) * (1 + .5 * np.sin(A * 5 + ph)); X = []; uv = []
        for j in range(nt):
            off = off if j or part == 7 else off * hk; u = j / (nt - 1); t = top + (lo - top) * (u ** (1.5 if top >= 1 else 1.)); o = off * (1. if part == 7 else np.where(t > .66, hk, 1.)) * np.minimum(1, .75 + u) * np.where(t > .97, .6, 1.) * (1 - .55 * (u > .99)); ov = np.where(t > .985, .0, 0); xz = skull(A, np.clip(t, .30, 1.)); g = np.maximum(np.linalg.norm(xz, axis=1, keepdims=True), 1e-6); xz = xz + xz / g * (o[:, None] + wide * np.clip(.35 - t, 0, 1)[:, None]) * (np.where(t > .99, 0., 1.)[:, None] if top >= 1 else 1.); P = HP(xz, t + off * .9 * np.clip((t - .55) / .45, 0, 1)); X.append(P); uv.append(np.stack([A / np.pi, 0 * A + u], 1))
        m.add(np.concatenate(X), grid(nt, na + 1), part, np.concatenate(uv), var=var, ao=.97, face_out=hc)
    I = lambda *k: (lambda A: np.interp(A, [np.radians(x) for x, _ in k], [y for _, y in k]))
    def blob(c, r, part, var, n=Z(10, 6), k=Z(6, 4)): rs = [np.sin(np.pi * (i + .5) / k) for i in range(k)]; m.tube([((c[0], c[1] - np.cos(np.pi * (i + .5) / k) * r[1], c[2]), r[0] * x, r[2] * x, r[2] * x) for i, x in enumerate(rs)], n, part, [i / k for i in range(k)], (1, 1), var=var)
    P3 = lambda x, t, z: np.array([x * hd, chin + t * hd, hz + z * hd])
    def tail(pts, rs, var): m.tube([(P3(*p), r * hd, r * hd * .8, r * hd * .8) for p, r in zip(pts, rs)], Z(10, 5), 6, np.linspace(0, 1, len(pts)), (1, 1), var=var)
    for i, hn in enumerate(q['hair']):
        v = i + 1; hat = q['hat'][i]; thin = .62 if hat else 1.
        fr = {'short': .70, 'mop': .60, 'part': .74, 'mush': .62, 'spiky': .68, 'mid': .60, 'crew': .80, 'white': .78, 'thin': .86}.get(hn, .64)
        if hn in ('short', 'part', 'crew', 'spiky', 'thin', 'white'): shell(I((0, fr), (45, fr - .02), (62, .52), (85, .40), (120, .22), (180, .16)), {'crew': .022, 'spiky': .085, 'part': .050, 'thin': .018, 'white': .035}.get(hn, .055), v, jag={'spiky': .11, 'crew': .01, 'part': .02, 'thin': .015}.get(hn, .05), ph=i, hk=.35 if hat else 1.)
        elif hn == 'mop': shell(I((0, .60), (50, .55), (80, .34), (120, .16), (180, .08)), .080, v, jag=.085, hk=.35 if hat else 1.)
        elif hn == 'mush': shell(I((0, .64), (60, .60), (90, .40), (130, .24), (180, .16)), .075, v, jag=.02, hk=.35 if hat else 1.)
        elif hn == 'mid': shell(I((0, .66), (40, .52), (70, .22), (110, -.02), (180, -.08)), .065, v, jag=.08, hk=.35 if hat else 1.)
        elif hn == 'long': shell(I((0, .63), (42, .58), (60, .10), (85, -.55), (180, -.80)), .065, v, jag=.07, nt=Z(9, 6), wide=.04, hk=.35 if hat else 1.)
        elif hn == 'bob': shell(I((0, .62), (48, .56), (62, .12), (100, .02), (180, .04)), .075, v, jag=.03, wide=.10, hk=.35 if hat else 1.)
        elif hn == 'perm':
            shell(I((0, .70), (45, .62), (65, .42), (95, .24), (180, .12)), .110, v, jag=.05, hk=.35 if hat else 1.)
        elif hn == 'bald': shell(I((0, .62), (66, .62), (74, .40), (110, .22), (180, .14)), .025, v, top=.60, jag=.01, nt=3, hk=.35 if hat else 1.)
        else: shell(I((0, .64), (48, .56), (64, .34), (95, .26), (180, .14)), .055, v, jag=.05, hk=.35 if hat else 1.)      # 束髮類
        if hn == 'pony': tail([(0, .72, -.46), (0, .74, -.62), (0, .50, -.74), (0, .15, -.74), (0, -.22, -.66)], [.07, .12, .13, .10, .03], v)
        if hn == 'twin':
            for s in (1, -1): tail([(s * .30, .62, -.10), (s * .46, .60, -.14), (s * .56, .36, -.14), (s * .54, .04, -.10)], [.06, .11, .11, .02], v)
        if hn == 'bun': blob(P3(0, 1.02, -.18), np.array([.15, .13, .15]) * hd, 6, v)
        if hn == 'topbun': blob(P3(0, .86, -.40), np.array([.15, .14, .13]) * hd, 6, v)
        if hn == 'lowbun': blob(P3(0, .26, -.50), np.array([.15, .13, .13]) * hd, 6, v)
        if hat:
            o = {'cap': .080, 'flat': .085, 'bucket': .090, 'sun': .105}[hat]; e = {'cap': .70, 'flat': .74, 'bucket': .66, 'sun': .66}[hat]; shell(lambda A: 0 * A + e, o, v, part=7, jag=0., na=Z(24, 10), nt=Z(6, 4))
            A = np.linspace(-np.pi, np.pi, Z(24, 12) + 1); f = np.clip(np.cos(A * (1. if hat in ('sun', 'bucket') else 1.15)), 0, 1) ** .7 * (np.abs(A) < 1.36)
            out = {'cap': .30 * f, 'flat': .16 * f, 'bucket': .17 + 0 * A, 'sun': .36 + 0 * A}[hat]; dn = {'cap': .05 * f, 'flat': .04 * f, 'bucket': .12 + 0 * A, 'sun': .07 + 0 * A}[hat]; xz = skull(A, e + 0 * A, o); d = xz / np.linalg.norm(xz, axis=1, keepdims=True)
            if hat in ('cap', 'flat'): d = d * .25 + np.array([0, .9])
            m.add(np.concatenate([HP(xz, e + 0 * A), HP(xz + d * out[:, None], e - dn)]), grid(2, len(A)), 7, np.concatenate([np.stack([A / np.pi, 0 * A + 1.02], 1), np.stack([A / np.pi, 0 * A + 1.3], 1)]), var=v, ao=.9, face_out=hc - [0, 5., 0])
    # ---- 配件
    for i, ex in enumerate(q['extra']):
        v = i + 1 if q['extra'][0] != q['extra'][1] else 0
        if ex is None or (v == 0 and i == 1): continue
        if ex in ('bag', 'case'):
            bx = -(h + .075 * S) if ex == 'bag' else -(ax + .035); by = hipy - .02 * H if ex == 'bag' else top - al * 1.12; sz = np.array([.045, .105, .13] if ex == 'bag' else [.04, .13, .19]) * S; zz = .0 if ex == 'bag' else az
            m.tube([((bx, by + k * sz[1], zz), sz[0] * r, sz[2] * r, sz[2] * r) for k, r in ((-1, .9), (-.8, 1), (.8, .95), (1, .8))], Z(10, 6), 8, (0, .1, .9, 1), (1, 1), p=4., var=v, limb=0 if ex == 'bag' else 4)
            if ex == 'bag':
                a0 = np.array([bx, by + sz[1], 0]); a1 = np.array([sw * .62, sh + .012, lean(sh)]); 
                for z0, zc in ((.05, c + .025 + b * .6), (-.05, -(c + .025))):
                    pts = np.array([a0 + [0, 0, z0], a0 * .55 + a1 * .45 + [0, 0, zc], a1 + [0, 0, 0]]); wv = np.array([.014 * S, .014 * S, 0]); m.add(np.concatenate([pts - wv, pts + wv]), grid(2, 3), 8, [[0, .5]] * 6, var=v, face_out=np.array([0, sh * .8, 0]))
        if ex == 'pack': m.tube([((0, hipy + L * k, lean(hipy + L * k) - c - .055 * S), .125 * S * r, .06 * S * r, .06 * S * r) for k, r in ((.22, .85), (.32, 1), (.75, 1), (.92, .75))], Z(12, 6), 8, (0, .1, .8, 1), (1, 1), p=3.4, var=v)
        if ex == 'hood': m.tube([((0, sh - .012 * H + k, lean(sh) - .030 * S - k * .3), .098 * S * r, .075 * S * r, .105 * S * r) for k, r in ((-.02, .95), (.012, 1.12), (.040, 1.05), (.046, .82))], Z(16, 8), 0, (.96, 1., 1.02, 1.03), var=v, ao=.9)
        if ex == 'towel': m.tube([((0, sh - .004 * H + k, lean(sh) - .012 * S), .092 * S * r, .080 * S * r, .088 * S * r) for k, r in ((-.02, 1.15), (.010, 1.18), (.036, .92))], Z(16, 8), 12, (0, .5, 1), var=v)
        if ex == 'shawl': n = Z(20, 10); A = np.linspace(-np.pi, np.pi, n + 1); rows = [(1.06, .065 * S, .06 * S), (.92, sw * 1.10, c * 1.16), (.60, sw * 1.22, c * 1.32)]; X = np.concatenate([np.stack([ell(A, x, z, z, 2.2)[:, 0], hipy + L * t + 0 * A - (.10 * L * np.abs(np.cos(A)) if t < .7 else 0), ell(A, x, z, z, 2.2)[:, 1] + lean(hipy + L * t)], 1) for t, x, z in rows]); m.add(X, grid(3, n + 1), 8, np.concatenate([np.stack([A / np.pi, 0 * A + k / 2], 1) for k in range(3)]), var=v, ao=.95, face_out=np.array([0, hipy, 0]))
    # ---- 手機與傘
    ey = chin + .44 * hd; A0, _, E0, _ = POSES['phone']; b0 = np.array([0, top - .5 * al * (np.cos(A0) + np.cos(A0 + E0)) + .035, az - .5 * al * (np.sin(A0) + np.sin(A0 + E0)) + .012]); m.tube([(b0 + [0, k * .075, 0], .038, .005, .005) for k in (-1, 1)], 4, 9, (0, 1), (1, 1), p=8.)
    uy = H + .26; n = 8; A = np.linspace(-np.pi, np.pi, n + 1); X = np.concatenate([np.stack([np.sin(A) * r, 0 * A + uy + y, np.cos(A) * r + .04], 1) for r, y in ((.001, .13), (.34, .06), (.60, -.12))]); m.add(X, grid(3, n + 1), 10, np.concatenate([np.stack([A / np.pi * 4, 0 * A + k / 2], 1) for k in range(3)]), face_out=np.array([0, uy - 1, 0]))
    m.tube([((.12 * S, sh - .16 * H, .20 * S), .009, .009, .009), ((.03, uy + .12, .04), .007, .007, .007)], 4, 11, (0, 1))
    return m.done(), dict(sh=(ax - .012, top, az), elbow=top - al * .5, hip=(lx, hipy + .02 * H), knee=(hipy + .02 * H + an) / 2, eye=ey, h=H, hd=hd, chin=chin)

# ---------- 姿勢：與 crowd_body.gdshader 的 pose_arm() 相同 ----------
POSES = {'idle': (.06, .07, -.22, 0.), 'cheer': (-2.80, -.24, -.30, 0.), 'phone': (-.90, .02, -1.45, .115), 'shock': (-.72, .02, -2.38, .10)}      # 肩前後、肩外張、肘、往內
SIT = {'idle': ((-.26, .10, -1.02, .06), (-.20, .16, -1.22, .22))}      # 坐著時不同的手勢：手放膝上、雙手交握；其他沿用 POSES
def seat_y(j): return max(.53, j['knee'] + .05)      # 坐著時髖部的高度：椅面 0.44 m，個子小的腳會懸空
def rx(a): s, c = np.sin(a), np.cos(a); return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
def rz(a): s, c = np.sin(a), np.cos(a); return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
def posed(g, j, pose, var, sit=False):
    V, N = g['V'].copy(), g['N'].copy(); part = np.round(g['col'][:, 0] * 25.5).astype(int); vr = np.round(g['col'][:, 1] * 4).astype(int); limb = g['uv2'][:, 0]; t = g['uv2'][:, 1]; a, o, e, i = SIT[pose][var] if sit and pose in SIT else POSES[pose]; sx, sy, sz = j['sh']; u = j['h'] / 1.70
    for s in (1, -1):
        k = (limb == 1) & (np.sign(V[:, 0]) == s); w = np.clip((t[k] - .42) / .16, 0, 1); w = w * w * (3 - 2 * w); c = np.array([sx * s, j['elbow'], sz]); v = V[k] - c; n = N[k]; ca, sa = np.cos(e * w), np.sin(e * w); R = lambda q: np.stack([q[:, 0], ca * q[:, 1] - sa * q[:, 2], sa * q[:, 1] + ca * q[:, 2]], 1)
        v = R(v) + c; n = R(n); c = np.array([sx * s, sy, sz]); m = rz(o * s) @ rx(a); V[k] = (v - c) @ m.T + c; N[k] = n @ m.T; V[k, 0] -= s * i * t[k] * u
    if sit:      # 大腿往前、小腿垂下，裙子跟著大腿轉折，整個人降到椅面高度
        hy, hz, kn = j['hip'][1], .004, j['knee']; tuck = (1.42, 1.62)[var]
        k = ((limb == 2) | (limb == 3) | (part == 13)) & (V[:, 1] < hy + .06); y0 = V[k, 1]; w = lambda a, b: (lambda q: q * q * (3 - 2 * q))(np.clip((a - y0) / (a - b), 0, 1))
        def turn(v, n, ang, y): ca, sa = np.cos(ang), np.sin(ang); c = np.array([0, y, hz]); R = lambda q: np.stack([q[:, 0], ca * q[:, 1] - sa * q[:, 2], sa * q[:, 1] + ca * q[:, 2]], 1); return R(v - c) + c, R(n)
        r = (limb == 3) | (part == 13) & (V[:, 1] < hy); f = np.clip((hy + .06 - V[r, 1]) / .22, 0, 1); V[r, 2] = hz + (V[r, 2] - hz) * (1 - .52 * f); V[r, 0] *= 1 - .20 * f      # 裙子坐下時壓扁
        v, n = turn(V[k], N[k], tuck * w(kn + .05, kn - .05), kn); v, n = turn(v, n, -1.42 * w(hy + .06, hy - .06), hy); V[k] = v; N[k] = n; V[:, 1] -= hy - seat_y(j); V[:, 2] -= .20
    show = ((vr == 0) | (vr == var + 1)) & (part != 10) & (part != 11) & ((limb != 4) | (not sit)) & ((part != 9) | (pose == 'phone')); F = g['F'][show[g['F']].all(1)]; return V, N, F, part
CELL = (48, 96); LOWCELL = 72; SS = 3; COLS = 42; WORLD = (1.2, 2.4)      # 站姿 48 x 96 像素，坐姿 48 x 72（高 1.8 m）
def cell(args):
    ti, var, pose, view, sit = args; tall = LOWCELL if sit else CELL[1]; g, j = LOW[ti]; q = T[ti]; V, N, F, part = posed(g, j, pose, var, sit); a = (0, 60, 120, 180)[view] * np.pi / 180; R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); V = V @ R.T; N = N @ R.T
    if sit: V = V @ rx(.24).T + [0, .06, 0]; N = N @ rx(.24).T      # 略微俯看，正面才看得出大腿
    W, Hh = CELL[0] * SS, tall * SS; px = (V[:, 0] / WORLD[0] + .5) * W; py = (1 - V[:, 1] / (tall / 40)) * Hh; Zb = np.full((Hh, W), -9.); out = np.zeros((Hh, W, 8))
    for f in F:
        x, y = px[f], py[f]; d = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if abs(d) < 1e-6: continue
        x0, x1 = max(int(x.min()), 0), min(int(x.max()) + 1, W - 1); y0, y1 = max(int(y.min()), 0), min(int(y.max()) + 1, Hh - 1)
        if x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5); b1 = ((X - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (Y - y[0])) / d; b2 = ((x[1] - x[0]) * (Y - y[0]) - (X - x[0]) * (y[1] - y[0])) / d; b0 = 1 - b1 - b2; ok = (b0 >= -.001) & (b1 >= -.001) & (b2 >= -.001)
        z = b0 * V[f[0], 2] + b1 * V[f[1], 2] + b2 * V[f[2], 2]; sub = Zb[y0:y1 + 1, x0:x1 + 1]; ok &= z > sub
        if not ok.any(): continue
        sub[ok] = z[ok]; B = np.stack([b0[ok], b1[ok], b2[ok]], 1); uv = B @ g['uv'][f]; n = B @ N[f]; n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6); ao = B @ g['col'][f, 3]; pt = part[f[0]]
        w = np.zeros((len(uv), 6))      # 上衣 膚 髮 下身 配件 白
        if pt == 0: w[:, 0] = 1; paint_top(w, uv, ti, var)
        elif pt == 1: k = uv[:, 1] < q['slv']; w[k, 0] = 1; w[~k, 1] = 1
        elif pt == 2: k = uv[:, 1] < q['pan']; w[k, 3] = 1; w[~k, 1] = 1
        elif pt == 13: w[:, 0 if q['n'] == '女童' else 3] = 1
        elif pt == 4: w[:, 1] = 1
        elif pt == 5:
            ex = np.abs(uv[:, 0]); top = ((uv[:, 1] > .80) | (ex > .5) & (uv[:, 1] > .35)) & (ti != 6 or var != 0); w[~top, 1] = 1; w[top, 2] = 1; k = (np.abs(ex - .145) < .050) & (np.abs(uv[:, 1] - .42) < (.022 if ti in (6, 7) else .062)); w[k & ~top] = 0
        elif pt == 6: w[:, 2] = 1
        elif pt in (7, 8): w[:, 4] = 1
        elif pt == 12: w[:, 5] = 1
        lit = np.clip(n @ np.array([.30, .62, .72]) * .5 + .5, 0, 1); sh = (.70 + .30 * np.clip((lit - .50) / .12, 0, 1)) * (.75 + .25 * ao) * (1.12 if pt == 5 else 1.); r = out[y0:y1 + 1, x0:x1 + 1]; r[ok] = np.concatenate([w[:, :3], np.ones((len(w), 1)), w[:, 3:5], np.clip(sh * .85, 0, 1)[:, None], w[:, 5:6]], 1)
    # 外緣一圈深色，遠看輪廓才清楚
    cov = out[..., 3] > 0; e = cov & ~(np.roll(cov, 1, 0) & np.roll(cov, -1, 0) & np.roll(cov, 1, 1) & np.roll(cov, -1, 1)); out[e, 6] *= .55
    return out.reshape(tall, SS, CELL[0], SS, 8).mean((1, 3))
def paint_top(w, uv, ti, var):
    x = np.abs(uv[:, 0]); y = uv[:, 1]
    if ti == 2: v = x < .02 + .13 * np.clip((y - .42) / .6, 0, 1); w[v] = 0; w[v, 5] = 1; k = v & (x < .035); w[k] = 0; w[k, 4] = 1
    if ti == 6: v = x < .02 + .16 * np.clip((y - .55) / .5, 0, 1); w[v] = 0; w[v, 5] = 1
def pack(x):      # 頂點色會與每個人的衣服顏色相乘，所以部位與款式放在 UV2.x：動作種類 + 部位 × 8 + 款式 × 128
    q = x['uv2'].copy(); q[:, 0] += np.round(x['col'][:, 0] * 25.5) * 8 + np.round(x['col'][:, 1] * 4) * 128; return q
def glb(path, meshes):
    g = Glb(); ms = []
    for n, x in meshes: at = dict(POSITION=g.acc(f4(x['V']), 5126, 'VEC3', 34962, True), NORMAL=g.acc(f4(x['N']), 5126, 'VEC3', 34962), TEXCOORD_0=g.acc(f4(x['uv']), 5126, 'VEC2', 34962), TEXCOORD_1=g.acc(f4(pack(x)), 5126, 'VEC2', 34962), COLOR_0=g.acc(np.ascontiguousarray(np.clip(np.concatenate([np.ones((len(x['col']), 3)), x['col'][:, 3:]], 1) * 255 + .5, 0, 255).astype('u1')), 5121, 'VEC4', 34962, norm=True)); ms.append(dict(name=n, primitives=[dict(attributes=at, indices=g.acc(np.ascontiguousarray(x['F'].reshape(-1).astype('<u4')), 5125, 'SCALAR', 34963), material=0)]))
    js = dict(asset=dict(version='2.0', generator='dream-keiba art/tools'), scene=0, scenes=[dict(nodes=list(range(len(ms))))], nodes=[dict(name=n, mesh=i) for i, (n, _) in enumerate(meshes)], meshes=ms, materials=[dict(name='crowd')], accessors=g.a, bufferViews=g.v, buffers=[dict(byteLength=len(g.b))])
    j = json.dumps(js, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); b = bytes(g.b) + b'\0' * (-len(g.b) % 4); open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b)
LOW = [person(q, False) for q in T]
if __name__ == '__main__':
    from multiprocessing import Pool; from PIL import Image
    HI = [person(q, True) for q in T]; glb(OUT + 'crowd.glb', [('H%d' % i, x[0]) for i, x in enumerate(HI)] + [('L%d' % i, x[0]) for i, x in enumerate(LOW)])
    arr = lambda n, f: 'const vec4 %s[%d] = { %s };\n' % (n, len(T), ', '.join('vec4(%s)' % ', '.join('%.4f' % v for v in f(q, j)) for q, (_, j) in zip(T, LOW)))
    open(OUT + 'crowd_types.gdshaderinc', 'w').write('// 由 tools/build_crowd.py 產生，請勿手改\n' + arr('ARM', lambda q, j: (*j['sh'], j['elbow'])) + arr('LEG', lambda q, j: (j['hip'][0], j['hip'][1], j['knee'], j['eye'])) + arr('WEAR', lambda q, j: (q['slv'], q['pan'], j['h'], j['hd'])) + 'const float SEAT[%d] = { %s };\n' % (len(T), ', '.join('%.4f' % (j['hip'][1] - seat_y(j)) for _, j in LOW)))
    jobs = [(t, v, p, w, s) for s in (False, True) for t in range(len(T)) for v in (0, 1) for p in POSES for w in range(4)]
    with Pool() as pool: C = pool.map(cell, jobs, 8)
    half = len(C) // 2; rows = -(-half // COLS); im = np.zeros((rows * (CELL[1] + LOWCELL), COLS * CELL[0], 8))      # 上半站姿、下半坐姿
    for i, c in enumerate(C): y, x = divmod(i % half, COLS); y = y * CELL[1] if i < half else rows * CELL[1] + y * LOWCELL; im[y:y + len(c), x * CELL[0]:(x + 1) * CELL[0]] = c
    im = (np.clip(im, 0, 1) * 255 + .5).astype('u1'); Image.fromarray(im[..., :4], 'RGBA').save(OUT + 'crowd_a.png'); Image.fromarray(im[..., 4:], 'RGBA').save(OUT + 'crowd_b.png')
    for i, q in enumerate(T): print(q['n'], '近', len(HI[i][0]['F']), '群', len(LOW[i][0]['F']))
    print('圖卡', im.shape)
