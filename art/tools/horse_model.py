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

def build(tris=5200):
    P = prims(); V, N, F = polygonize(P, (0, -.03, -1.12), (.42, 2.16, 1.72), .0105, tris); m = Mesh(NAMES)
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
        X = drape(P, O, Dv, off); Nn = grad(P, X); m.add(X, Nn, orient(X, grid_faces(*shape), Nn), wb if wb is not None else skin(P[:1], X, NAMES), part, uv, ao=.95)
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
    hd = P[2]; nax = hd.n
    def ring(t, tilt, w):
        th = np.linspace(0, 2 * np.pi, 13); O = []; D = []
        for e in (-w, w):
            for a in th: O.append(hd.a + hd.d * hd.L * (t + e + tilt * np.cos(a)) + hd.n * -.03); D.append(np.array([np.sin(a), 0, 0]) + hd.n * np.cos(a))
        strip(np.array(O), np.array(D), (2, 13), .006, 5, wb=m.rigid(26, 'Head'), P=P[2:3])
    ring(.62, .0, .016); ring(.13, .05, .014)
    for s in (1, -1):
        ts = np.linspace(.15, .80, 7); O = []; D = []
        for e in (-.008, .008):
            for t in ts: O.append(hd.a + hd.d * hd.L * t + hd.n * (-.055 + e + .01 * t)); D.append([s, 0, 0])
        strip(np.array(O), np.array(D, float), (2, 7), .006, 5, wb=m.rigid(14, 'Head'))
        # 眼、鼻孔
        for t, no, rad, part, sink in ((.30, .035, (.017, .021, .026), 3, .008), (.93, -.010, (.007, .012, .017), 7, .003)):
            c = drape(P, (hd.a + hd.d * hd.L * t + hd.n * no)[None], np.array([[s, 0, 0.]]), -sink)[0]
            la, lo = np.meshgrid(np.linspace(0, np.pi, 5), np.linspace(0, 2 * np.pi, 9), indexing='ij'); la = la.ravel(); lo = lo.ravel()
            n = np.stack([np.cos(la), np.sin(la) * np.cos(lo), np.sin(la) * np.sin(lo)], 1); R = np.stack([[1, 0, 0], hd.n, hd.d]); nn = n @ R; X = c + (n * rad) @ R
            fc2 = orient(X, grid_faces(5, 9), nn); m.add(X, nn, fc2, m.rigid(len(X), 'Head'), part)
    # 鬃毛
    nk = P[1]; nb = [(.04, 'Chest'), (.22, 'Neck1'), (.42, 'Neck1'), (.55, 'Neck2'), (.7, 'Neck2'), (.8, 'Neck3'), (.93, 'Neck3'), (1.03, 'Head')]
    ts = np.linspace(.24, 1.0, 25); X = []; Wm = []; UVm = []
    for i, t in enumerate(ts):
        o, up, dn, w = nk.f(t); c = nk.a + nk.d * nk.L * t + nk.n * o; bw = np.zeros(len(NAMES)); ln = 1.25 + .16 * np.sin(i * 1.9) + .1 * np.sin(i * 4.3)
        for (t0, b0), (t1, b1) in zip(nb[:-1], nb[1:]):
            if t0 <= t <= t1 or (t < nb[0][0] and t0 == nb[0][0]):
                q = np.clip((t - t0) / (t1 - t0), 0, 1); bw[NAMES.index(b0)] += 1 - q; bw[NAMES.index(b1)] += q; break
        for j, a in enumerate((.10, .0, -.30, -.62, -1.0)):
            a *= ln if j > 1 else 1.; e = (-.012, .014, .024, .022, .003)[j]
            X.append(drape(P[:3], c[None], np.array([[np.sin(a), 0, 0]]) + nk.n * np.cos(a), e)[0]); Wm.append(bw); UVm.append((i / 3., j / 4))
    X = np.array(X); Nn = grad(P[:3], X); m.add(X, Nn, orient(X, grid_faces(25, 5), Nn), np.array(Wm), 2, np.array(UVm), ao=.95)
    for x in (-.025, 0, .025): lock(m, [(x * .5, 1.985, 1.13), (x, 1.985, 1.185), (x * 1.3, 1.915, 1.255), (x * 1.2, 1.835, 1.315)], [.02, .022, .018, .004], [{'Head': 1}] * 4, 2, 4, .4)
    # 尾
    ps = [np.array(POS['Tail%d' % i]) for i in (1, 2, 3, 4)] + [np.array([0, .62, -1.03])]
    for i, (dx, dz, l) in enumerate([(0, 0, 1), (.035, .01, .93), (-.035, .01, .95), (.02, -.035, .9), (-.02, -.035, .97), (.015, .035, .82), (-.02, .035, .86)]):
        q = [ps[0] + [0, .0, .05]] + [p + np.array([dx, 0, dz]) * k for p, k in zip(ps, (.35, 1, 1.35, 1.2, .5))]; q[-1] = q[-2] + (q[-1] - q[-2]) * l
        lock(m, q, [.03, .034, .045, .052, .045, .008], [{'Pelvis': .5, 'Tail1': .5}, {'Tail1': 1}, {'Tail1': .4, 'Tail2': .6}, {'Tail2': .4, 'Tail3': .6}, {'Tail3': .4, 'Tail4': .6}, {'Tail4': 1}], 2, 5, .8)
    return m.done()
if __name__ == '__main__':
    import sys; from glb import write
    M = build(); print('頂點', len(M['V']), '三角面', len(M['F']), '骨骼', len(J)); write(sys.argv[1], 'Horse', JOINTS, M, {})
