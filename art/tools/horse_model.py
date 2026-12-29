"""純血馬網格與骨架。肩高約 1.6 m。"""
import numpy as np
from sdf import *
J = [('Root', None, (0, 0, 0)), ('Body', 'Root', (0, 1.30, 0)), ('Loin', 'Body', (0, 1.36, -.18)), ('Pelvis', 'Loin', (0, 1.38, -.42)),
     ('Chest', 'Body', (0, 1.34, .18)), ('Neck1', 'Chest', (0, 1.32, .58)), ('Neck2', 'Neck1', (0, 1.51, .80)), ('Neck3', 'Neck2', (0, 1.70, .99)),
     ('Head', 'Neck3', (0, 1.875, 1.16)), ('Ear.L', 'Head', (.05, 1.965, 1.145)), ('Ear.R', 'Head', (-.05, 1.965, 1.145)),
     ('Tail1', 'Pelvis', (0, 1.42, -.84)), ('Tail2', 'Tail1', (0, 1.36, -.97)), ('Tail3', 'Tail2', (0, 1.14, -1.04)), ('Tail4', 'Tail3', (0, .90, -1.05))]
FORE = [('Scapula', (.10, 1.46, .36)), ('Humerus', (.175, 1.07, .62)), ('Radius', (.165, .90, .40)), ('CannonF', (.155, .49, .435)), ('PasternF', (.15, .215, .425)), ('HoofF', (.15, .075, .50))]
HIND = [('Femur', (.12, 1.20, -.53)), ('Tibia', (.18, .93, -.33)), ('CannonH', (.145, .575, -.715)), ('PasternH', (.14, .235, -.69)), ('HoofH', (.14, .075, -.61))]
SOLE_F = (.15, 0, .53); SOLE_H = (.14, 0, -.58)
for sd, s in (('L', 1), ('R', -1)):
    for ch, root in ((FORE, 'Chest'), (HIND, 'Pelvis')):
        p = root
        for n, q in ch: J.append((n + '.' + sd, p, (q[0] * s, q[1], q[2]))); p = n + '.' + sd
NAMES = [j[0] for j in J]; JOINTS = [(n, NAMES.index(p) if p else -1, q) for n, p, q in J]; POS = {n: np.array(q, float) for n, _, q in J}

HA = np.array([0, 1.925, 1.13]); HD = np.array([0, -.455, .42]) / np.hypot(.455, .42); HN = np.array([0, .42, .455]) / np.hypot(.455, .42); HL = .6192
def hp(t, n, x=0.): return HA + HD * HL * t + HN * n + [x, 0, 0]      # 頭部座標：t 由頂到唇，n 朝臉的正面
def prims():
    P = [Loft((0, 1.27, -.92), (0, 1.27, .80), [  # 軀幹：臀、腰、胸
        (.0, .02, .03, .10, .05), (.05, .02, .13, .20, .16), (.14, .0, .245, .25, .235), (.26, .0, .265, .24, .265), (.38, .0, .235, .235, .245),
        (.50, .0, .225, .275, .255), (.62, .0, .235, .335, .262), (.74, .0, .295, .375, .245), (.84, -.01, .24, .36, .22), (.93, -.05, .16, .24, .18), (1., -.08, .05, .10, .07)],
        [(.12, 'Pelvis'), (.36, 'Pelvis'), (.44, 'Loin'), (.54, 'Body'), (.64, 'Chest')], .06)]
    P.append(Loft((0, 1.24, .46), (0, 1.90, 1.17), [  # 頸
        (.0, .03, .27, .25, .16), (.2, .02, .225, .215, .135), (.45, .015, .165, .16, .10), (.7, .01, .125, .125, .078), (.9, .0, .105, .115, .072), (1.02, -.01, .06, .08, .055)],
        [(.05, 'Chest'), (.22, 'Neck1'), (.42, 'Neck1'), (.52, 'Neck2'), (.68, 'Neck2'), (.78, 'Neck3'), (.92, 'Neck3'), (1.02, 'Head')], .13))
    P.append(Loft((0, 1.925, 1.13), (0, 1.47, 1.55), [  # 頭
        (.0, -.02, .05, .06, .055), (.10, -.03, .085, .125, .085), (.28, -.03, .098, .155, .100), (.42, -.03, .090, .135, .084), (.60, -.03, .078, .095, .060),
        (.78, -.03, .068, .072, .053), (.90, -.035, .064, .070, .058), (.97, -.04, .052, .060, .050), (1.01, -.045, .025, .035, .03)], 'Head', .05, p=2.3))
    def knob(t0, n0, x0, t1, n1, x1, r, k): a, b = hp(t0, n0, x0), hp(t1, n1, x1); P.append(Loft(a, b, [(0, 0, r * .7, r * .7, r * .7), (.5, 0, r, r, r), (1., 0, r * .7, r * .7, r * .7)], 'Head', k))
    knob(.93, -.088, 0, .97, -.086, 0, .020, .03)                                   # 下巴
    for s in (1, -1):
        knob(.20, .044, .062 * s, .33, .052, .066 * s, .017, .03)                    # 眉骨
        knob(.36, -.004, .074 * s, .58, -.020, .054 * s, .010, .03)                  # 顴嵴
        knob(.16, -.095, .058 * s, .30, -.110, .056 * s, .042, .05)                  # 咬肌
        knob(.885, .004, .043 * s, .955, -.012, .044 * s, .015, .025)                # 鼻翼
    sc, hu, ra, ca, pa, ho = [np.array(q) for _, q in FORE]
    def seg(a, b, rows, bone, k): P.append(Loft(a, b, rows, bone, k))
    for s, sd in ((1, 'L'), (-1, 'R')):
        m = lambda v: np.array(v) * [s, 1, 1]
        def seg(a, b, rows, bone, k): P.append(Loft(m(a), m(b), rows, bone + '.' + sd, k))
        seg(sc, hu, [(.1, 0, .09, .08, .06), (.5, 0, .11, .12, .072), (1., -.01, .06, .08, .055)], 'Scapula', .14)
        seg(hu, ra + [0, .02, 0], [(0, .0, .06, .07, .055), (.5, 0, .09, .11, .07), (1., 0, .08, .10, .062)], 'Humerus', .13)
        seg(ra + [0, .04, 0], ca, [(0, 0, .085, .095, .068), (.25, 0, .074, .078, .058), (.6, .005, .046, .046, .041), (.88, .004, .038, .040, .038), (1., .006, .041, .042, .041)], 'Radius', .05)
        seg(ca, pa, [(-.05, .006, .040, .044, .040), (.15, .0, .033, .040, .033), (.45, -.004, .025, .034, .025), (.8, -.005, .027, .036, .027), (1., -.004, .034, .042, .034)], 'CannonF', .02)
        seg(pa, ho, [(0, 0, .034, .040, .034), (.5, 0, .029, .031, .029), (1., 0, .036, .036, .037)], 'PasternF', .02)
        seg([.15, .088, .492], [.15, .004, .525], [(0, 0, .046, .046, .044), (.95, 0, .060, .062, .058), (1., 0, .058, .060, .056)], 'HoofF', .006)
        fe, ti, ch, ph, hh = [np.array(q) for _, q in HIND]
        seg(fe, ti, [(0, 0, .17, .20, .10), (.5, -.03, .15, .23, .11), (1., -.02, .07, .12, .062)], 'Femur', .14)
        seg(ti + [0, .02, 0], ch, [(0, -.01, .078, .09, .066), (.3, .0, .088, .080, .064), (.65, 0, .058, .055, .047), (.9, .0, .040, .050, .036), (1., 0, .043, .054, .038)], 'Tibia', .10)
        seg(ch + [0, .05, -.035], ch, [(0, 0, .02, .02, .018), (1., 0, .040, .035, .032)], 'CannonH', .04)
        seg(ch, ph, [(-.05, .002, .042, .050, .040), (.18, 0, .036, .046, .035), (.5, 0, .027, .034, .027), (.82, 0, .029, .036, .028), (1., 0, .035, .043, .035)], 'CannonH', .02)
        seg(ph, hh, [(0, 0, .035, .041, .035), (.5, 0, .030, .031, .030), (1., 0, .036, .036, .037)], 'PasternH', .02)
        seg([.14, .088, -.618], [.14, .004, -.585], [(0, 0, .045, .045, .043), (.95, 0, .058, .060, .054), (1., 0, .056, .058, .052)], 'HoofH', .006)
        seg((.045, 1.955, 1.135), (.062, 2.10, 1.175), [(0, 0, .024, .024, .022), (.45, 0, .022, .020, .030), (.8, 0, .012, .012, .018), (1., 0, .004, .004, .004)], 'Ear', .02)
    return P

# 材質分區：0 毛皮與蹄 2 鬃尾 3 眼 4 號碼布 5 皮具 6 鞍 7 蹄鐵以外的深色（鼻孔）
skin_ao = ao
class Mesh:
    def __init__(s, names): s.names = names; s.d = {k: [] for k in ('V', 'N', 'uv', 'uv2', 'col', 'W', 'F')}; s.n = 0
    def add(s, V, N, F, W, part, uv=None, uv2=None, g=0., b=0., ao=1.):
        n = len(V); one = np.ones(n); uv = np.stack([V[:, 2], V[:, 1]], 1) if uv is None else uv; uv2 = np.stack([V[:, 0], V[:, 1]], 1) if uv2 is None else uv2
        for k, x in zip(s.d, (V, N, uv, uv2, np.stack([one * part * 10 / 255, one * g, one * b, one * ao], 1), W, np.asarray(F) + s.n)): s.d[k].append(np.array(x, float))
        s.n += n
    def done(s): m = {k: np.concatenate(v) for k, v in s.d.items()}; m['F'] = m['F'].astype(int); return m
    def rigid(s, n, bone): W = np.zeros((n, len(s.names))); W[:, s.names.index(bone)] = 1; return W

def orient(V, F, N):
    F = np.asarray(F); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); bad = (fn * N[F].mean(1)).sum(1) < 0
    F = F.copy(); F[bad] = F[bad][:, ::-1]; return F
def grid_faces(a, b):
    i = np.arange(a * b).reshape(a, b); q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
    return np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
def drape(P, O, Dv, off, hi=.6):
    """從軸線往外找表面，讓布與皮帶貼合身體"""
    a = np.zeros(len(O)); b = np.full(len(O), hi)
    for _ in range(24):
        m = (a + b) / 2; ins = field(P, O + Dv * m[:, None]) < 0; a = np.where(ins, m, a); b = np.where(ins, b, m)
    return O + Dv * (a + off)[:, None]
def lock(m, pts, r, bones, part=2, sides=4, flat=.45, side=(1, 0, 0)):
    """一束毛髮"""
    pts = np.array(pts, float); n = len(pts); T = np.gradient(pts, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True)
    A = np.cross(T, side); A /= np.linalg.norm(A, axis=1, keepdims=True); B = np.cross(T, A); th = np.arange(sides) / sides * 2 * np.pi
    N = A[:, None] * np.cos(th)[None, :, None] + B[:, None] * np.sin(th)[None, :, None] * flat
    V = pts[:, None] + N * np.array(r)[:, None, None]; N = N / np.linalg.norm(N, axis=2, keepdims=True); i = np.arange(n * sides).reshape(n, sides); F = []
    for a in range(n - 1):
        for k in range(sides): l = (k + 1) % sides; F += [(i[a, k], i[a, l], i[a + 1, l]), (i[a, k], i[a + 1, l], i[a + 1, k])]
    V = V.reshape(-1, 3); N = N.reshape(-1, 3); W = np.zeros((len(V), len(m.names)))
    for v, bw in enumerate(bones):
        for bn, w in bw.items(): W[v * sides:(v + 1) * sides, m.names.index(bn)] = w
    uv = np.stack([np.tile(np.arange(sides) / sides, n), np.repeat(np.linspace(0, 1, n), sides)], 1)
    m.add(V, N, orient(V, F, N), W, part, uv, ao=np.repeat(np.linspace(.75, 1, n), sides))

def build(tris=5300):
    P = prims(); V, N, F = polygonize(P, (0, -.03, -1.12), (.42, 2.16, 1.72), .0105, tris, lambda V: .25 + .5 * ((V[:, 2] > 1.05) & (V[:, 1] > 1.40))); m = Mesh(NAMES)
    y, z = V[:, 1], V[:, 2]; W = skin(P, V, NAMES)
    mid = np.abs(V[:, 0]) < .012  # 中線兩側腿骨權重取平均
    for a, n in enumerate(NAMES):
        if n.endswith('.L'): b = NAMES.index(n[:-2] + '.R'); t = (W[mid, a] + W[mid, b]) / 2; W[mid, a] = W[mid, b] = t
    ax = np.array([0, -.45, .42]) / np.hypot(.45, .42); muz = (V - [0, 1.925, 1.13]) @ ax / .619
    dark = np.clip((.72 - y) / .30, 0, 1) + np.clip((muz - .80) / .15, 0, 1) * (z > 1.3) + ((y > 2.03) * .6)
    A = ao(P, V, N)
    for part, u, inv in ((0, np.arange(len(V)), F),):
        leg = (V[u, 0] < 0) * 1 + (z[u] < -.05) * 2
        m.add(V[u], N[u], inv, W[u], part, uv2=np.stack([V[u, 0], leg], 1), g=np.clip(dark[u], 0, 1), ao=A[u])
    def strip(O, Dv, shape, off, part, uv=None, wb=None, P=P):
        X = drape(P, O, Dv, off); Nn = grad(P, X); m.add(X, Nn, orient(X, grid_faces(*shape), Nn), wb if wb is not None else skin(P[:1], X, NAMES), part, uv, b=float(wb is not None), ao=.95)      # B = 1：頭上的皮帶，卸鞍後仍留著
    # 號碼布、鞍、肚帶
    def cloth(z0, z1, a0, a1, nz, na, off, part, flare=0.):
        zz, aa = np.meshgrid(np.linspace(z0, z1, nz), np.linspace(a0, a1, na), indexing='ij'); aa = aa.ravel(); zz = zz.ravel()
        O = np.stack([aa * 0, aa * 0 + 1.27, zz], 1); D = np.stack([np.sin(aa), np.cos(aa), aa * 0], 1)
        uv = np.stack([(zz - z0) / (z1 - z0), (aa - a0) / (a1 - a0)], 1); strip(O, D, (nz, na), off, part, uv)
    r = np.radians
    cloth(-.30, .30, r(-88), r(88), 6, 17, .012, 4); cloth(-.16, .22, r(-42), r(42), 4, 9, .026, 6); cloth(.09, .17, r(89), r(271), 2, 13, .010, 5)
    # 鞍橋
    for z0, h in ((-.17, .012), (.20, .016)):
        pts = [(x, drape(P, np.array([[0, 1.27, z0]]), np.array([[np.sin(x), np.cos(x), 0]]), .03 + h * (1 - abs(x) / .6))[0]) for x in np.linspace(-.6, .6, 7)]
        lock(m, [p for _, p in pts], [.012, .018, .022, .024, .022, .018, .012], [{'Chest': 1. if z0 > 0 else .35, 'Body': 0. if z0 > 0 else .65}] * 7, 6, 4, .9, (0, 0, 1))
    # 籠頭：鼻革、額革、頰革
    hd = P[2]; PH = P[2:3] + [q for q in P[3:] if q.bones[0][1] == 'Head']      # 頭部含眉骨、鼻翼等
    def ring(t, tilt, w):
        th = np.linspace(0, 2 * np.pi, 25); O = []; D = []
        for e in (-w, 0, w):
            for a in th: O.append(hd.a + hd.d * hd.L * (t + e + tilt * np.cos(a)) + hd.n * -.03); D.append(np.array([np.sin(a), 0, 0]) + hd.n * np.cos(a))
        strip(np.array(O), np.array(D), (3, 25), .007, 5, wb=m.rigid(75, 'Head'), P=PH)
    ring(.60, .0, .014); ring(.125, .045, .013)
    def shell(rings, part, g=0., ao=1., uv=None, out=None, close=True, rim=False):      # rim：最外圈法線與皮膚一致
             # 由多圈點連成的曲面，法線取平均
        X = np.array(rings); a, b = X.shape[:2]; X = X.reshape(-1, 3); f = grid_faces(a, b); f = orient(X, f, np.tile(out, (len(X), 1))); n = np.zeros_like(X); c = np.cross(X[f[:, 1]] - X[f[:, 0]], X[f[:, 2]] - X[f[:, 0]])
        for k in range(3): np.add.at(n, f[:, k], c)
        n = n.reshape(a, b, 3)
        if close: q = n[:, 0] + n[:, -1]; n[:, 0] = q; n[:, -1] = q
        n = n.reshape(-1, 3); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        ao = np.repeat(np.broadcast_to(ao, a), b).astype(float)
        if rim: ao[-3 * b:] *= skin_ao(P, X[-3 * b:], grad(PH, X[-3 * b:]))
        if rim: n[-b:] = grad(PH, X[-b:]); q = n[-2 * b:-b] + grad(PH, X[-2 * b:-b]); n[-2 * b:-b] = q / np.linalg.norm(q, axis=1, keepdims=True)
        m.add(X, n, f, m.rigid(len(X), 'Head'), part, uv, np.stack([X[:, 0], X[:, 0] * 0], 1), g=np.repeat(np.broadcast_to(g, a), b), ao=ao)
    for s in (1, -1):
        ts = np.linspace(.14, .775, 12); O = []; D = []
        for e in (-.008, .008):
            for t in ts: O.append(hp(t, -.058 + e + .032 * max(t - .3, 0) / .5)); D.append([s, 0, 0])
        strip(np.array(O), np.array(D, float), (2, 12), .006, 5, wb=m.rigid(24, 'Head'), P=PH)
        side = lambda t, n, off: drape(PH, hp(t, n)[None], np.array([[s, 0, 0.]]), off)[0]
        # 銜鐵環
        c = side(.808, -.026, .010); th = np.linspace(0, 2 * np.pi, 13); shell([[c + (HD * np.cos(a) + HN * np.sin(a)) * (.021 + .0035 * np.cos(b)) + np.array([s, 0, 0]) * .0035 * np.sin(b) for a in th] for b in np.linspace(0, 2 * np.pi, 5)[::-1]], 8, out=[s, 0, 0])
        # 眼球：露出的部分為球面，UV 以眼角為 ±1
        c = side(.292, .022, -.0165); R = .0265; th = np.linspace(0, 2 * np.pi, 17); la = np.linspace(.02, 1.25, 6); ax = np.array([s * .97, 0, 0]) + HD * .10 + HN * .22; ax /= np.linalg.norm(ax); eu = HD - ax * (HD @ ax); eu /= np.linalg.norm(eu); ev = HN - ax * (HN @ ax) - eu * (HN @ eu); ev /= np.linalg.norm(ev)
        dv = np.array([[eu * np.sin(l) * np.cos(a) + ev * np.sin(l) * np.sin(a) + ax * np.cos(l) for a in th] for l in la]); X = (c + dv * R).reshape(-1, 3); dv = dv.reshape(-1, 3)
        m.add(X, dv, orient(X, grid_faces(6, 17), dv), m.rigid(len(X), 'Head'), 3, np.stack([dv @ eu, dv @ ev], 1))
        # 眼瞼：杏形開口，由眼球表面過渡到臉
        def lid(a, k, lift):
            u, v = np.cos(a), np.sin(a); x = .0235 * k * u; y = (.0150 if v > 0 else .0115) * (abs(v) ** 1.25) * np.sign(v) * (k + .15 * (k - 1)) - .0025 * u; q = min(np.hypot(x, y) / R, .97); return c + eu * x + ev * y + ax * (np.sqrt(1 - q * q) * R + lift)
        r0 = [lid(a, 1., -.0015) for a in th]; r1 = [lid(a, 1.03, .0022) for a in th]; r2 = [lid(a, 1.22, .0030) for a in th]; r3 = []
        for a in th:
            p = c + eu * .0235 * 1.95 * np.cos(a) + ev * (.030 if np.sin(a) > 0 else .025) * np.sin(a); o = np.array([0, p[1], p[2]]); r3.append(drape(PH, o[None], np.array([[s, 0, 0.]]), -.0030)[0])
        shell([r0, r1, r2, [a * .55 + b * .45 for a, b in zip(r2, r3)], r3], 0, (1., .95, .30, 0., 0.), (.25, .45, .85, 1., 1.), out=ax, rim=True)
        # 鼻孔：逗號形的深色凹面，外圍一圈鼻翼
        g = [];
        for k, off in ((0., .0016), (.80, .0020), (1.0, .0038), (1.35, .0028), (1.75, -.0025)):
            g.append([side(.922 + (.0215 * k * np.cos(a) + .004 * np.sin(a)) / HL, -.004 - .010 * k * np.cos(a) * .55 + (.0125 - .0045 * np.cos(a)) * k * np.sin(a), off) for a in th])
        shell(g[:3], 7, out=[s, 0, 0]); shell(g[2:], 0, (1., .9, .75), (.45, .9, 1.), out=[s, 0, 0], rim=True)
    # 鬃毛
    nk = P[1]; nb = [(.04, 'Chest'), (.22, 'Neck1'), (.42, 'Neck1'), (.55, 'Neck2'), (.7, 'Neck2'), (.8, 'Neck3'), (.93, 'Neck3'), (1.03, 'Head')]
    def bone(t):
        bw = np.zeros(len(NAMES)); t = max(t, nb[0][0])
        for (t0, b0), (t1, b1) in zip(nb[:-1], nb[1:]):
            if t0 <= t <= t1: q = (t - t0) / (t1 - t0); bw[NAMES.index(b0)] += 1 - q; bw[NAMES.index(b1)] += q; break
        return bw
    def neck(t, a, off): o = nk.f(t)[0]; c = nk.a + nk.d * nk.L * t + nk.n * o; return drape(PN, c[None], np.array([[np.sin(a), 0, 0]]) + nk.n * np.cos(a), off)[0]
    PN = P[:3]; ts = np.linspace(.22, 1.0, 20); an = (.13, .0, -.28, -.55); X = []; Wm = []; UVm = []      # 底層貼頸，外層為一束束的鬃毛
    for i, t in enumerate(ts):
        for j, a in enumerate(an): X.append(neck(t, a, (-.012, .016, .018, .004)[j])); Wm.append(bone(t)); UVm.append((i * .9, j / 6))
    X = np.array(X); Nn = grad(PN, X); m.add(X, Nn, orient(X, grid_faces(20, 4), Nn), np.array(Wm), 2, np.array(UVm), ao=np.tile([.9, .95, .8, .6], 20))
    def ribbon(C, w, Nr, Wr, u0, thick=.0055, ao=(.95, 1., .95, .9, .85)):      # 中間隆起、末端收尖的髮束
        C = np.array(C); T = np.gradient(C, axis=0); B = np.cross(T, Nr); B /= np.linalg.norm(B, axis=1, keepdims=True); n = len(C); X = []; Nn = []; uv = []; W2 = []; A2 = []
        for i in range(n):
            for e in (-1, 0, 1): X.append(C[i] + B[i] * e * w[i] / 2 + Nr[i] * (thick * (e == 0) * w[i] / max(w))); q = Nr[i] + B[i] * e * .75; Nn.append(q / np.linalg.norm(q)); uv.append((u0 + e * .5, i / (n - 1))); W2.append(Wr[i]); A2.append(ao[min(i, 4)])
        X = np.array(X); Nn = np.array(Nn); m.add(X, Nn, orient(X, grid_faces(n, 3), Nn), np.array(W2), 2, np.array(uv), ao=np.array(A2))
    rs = np.random.default_rng(4); nr = 30
    for i in range(nr):
        t = .225 + .765 * (i + .5) / nr; ln = (1.02 + .30 * rs.random()) * (1. - .25 * max(t - .85, 0) / .15); sw = rs.normal() * .012 - .015; lay = .003 * (i % 2)
        a5 = np.linspace(.04, -ln, 6); C = [neck(min(t + sw * k * k / 9, 1.), a, (.0165, .022, .021, .018, .013, .005)[k] + lay) for k, a in enumerate(a5)]; Nr = grad(PN, np.array(C)); wd = .038 * (.9 + .4 * rs.random())
        ribbon(C, np.array([.9, 1.05, 1.1, .92, .55, .06]) * wd, Nr, [bone(min(t + sw * k * k / 9, 1.)) for k in range(6)], i * 1.7)
    # 額毛：由兩耳間往前垂在額頭
    PF = P[1:3] + PH[1:]; hw = np.zeros(len(NAMES)); hw[NAMES.index('Head')] = 1
    for i, (x0, x1, l, w) in enumerate([(-.026, -.050, .23, .022), (.024, .046, .21, .022), (-.014, -.024, .30, .026), (.013, .026, .28, .026), (0, .004, .33, .028)]):
        C = []
        for k, q in enumerate(np.linspace(0, 1, 6)): x = x0 + (x1 - x0) * q ** .7; C.append(drape(PF, hp(-.03 + l * q, -.03, x * .5)[None], (HN + np.array([x * 6, 0, 0]))[None] - HD * .8 * max(.3 - q, 0), (.008, .011, .009, .006, .003, .001)[k] + .0012 * i)[0])
        ribbon(C, np.array([.8, 1.1, 1.1, .9, .55, .08]) * w, grad(PF, np.array(C)), [hw] * 6, 60 + i * 1.7, .004)
    # 尾
    ps = [np.array(POS['Tail%d' % i]) for i in (1, 2, 3, 4)] + [np.array([0, .62, -1.03])]
    for i, (dx, dz, l) in enumerate([(0, 0, 1), (.035, .01, .93), (-.035, .01, .95), (.02, -.035, .9), (-.02, -.035, .97), (.015, .035, .82), (-.02, .035, .86)]):
        q = [ps[0] + [0, .0, .05]] + [p + np.array([dx, 0, dz]) * k for p, k in zip(ps, (.35, 1, 1.35, 1.2, .5))]; q[-1] = q[-2] + (q[-1] - q[-2]) * l
        lock(m, q, [.03, .034, .045, .052, .045, .008], [{'Pelvis': .5, 'Tail1': .5}, {'Tail1': 1}, {'Tail1': .4, 'Tail2': .6}, {'Tail2': .4, 'Tail3': .6}, {'Tail3': .4, 'Tail4': .6}, {'Tail4': 1}], 2, 5, .8)
    return m.done()
if __name__ == '__main__':
    import sys; from glb import write
    M = build(); print('頂點', len(M['V']), '三角面', len(M['F']), '骨骼', len(J)); write(sys.argv[1], 'Horse', JOINTS, M, {})
