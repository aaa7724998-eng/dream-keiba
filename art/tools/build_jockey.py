"""騎師：獨立骨架，與馬共用根節點空間（同一個 transform 疊上去就在馬背上）。靜止姿勢為站姿，方便之後做落馬。"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sdf import *; from glb import write
from horse_model import Mesh, grid_faces, orient, drape, POS as HP
import horse_anim as H
from chain3d import *
J = [('Root', None, (0, 0, 0)), ('Hips', 'Root', (0, .86, 0)), ('Spine', 'Hips', (0, .98, 0)), ('Chest', 'Spine', (0, 1.16, 0)), ('Neck', 'Chest', (0, 1.36, -.005)), ('Head', 'Neck', (0, 1.425, .01))]
for sd, s in (('L', 1), ('R', -1)):
    J += [('Thigh.' + sd, 'Hips', (.085 * s, .84, 0)), ('Shin.' + sd, 'Thigh.' + sd, (.085 * s, .45, .005)), ('Foot.' + sd, 'Shin.' + sd, (.085 * s, .075, -.02)),
          ('UpperArm.' + sd, 'Chest', (.165 * s, 1.32, -.005)), ('ForeArm.' + sd, 'UpperArm.' + sd, (.215 * s, 1.07, -.005)), ('Hand.' + sd, 'ForeArm.' + sd, (.235 * s, .84, .01))]
J.append(('Whip', 'Hand.R', (-.235, .80, .03)))
NAMES = [j[0] for j in J]; JOINTS = [(n, NAMES.index(p) if p else -1, q) for n, p, q in J]; POS = {n: np.array(q, float) for n, _, q in J}
# 分區：0 勝負服 1 袖 2 白褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 各自的鬆緊帶 13 下巴帶 14 頭髮 15 馬尾（長髮才顯示）
def prims():
    P = [Loft((0, .80, 0), (0, 1.40, 0), [(0, 0, .07, .09, .10), (.12, 0, .10, .125, .150), (.3, 0, .095, .10, .130), (.55, 0, .105, .105, .150), (.78, 0, .10, .11, .175), (.93, -.0, .07, .08, .14), (1., 0, .045, .05, .06)], [(.12, 'Hips'), (.32, 'Spine'), (.5, 'Spine'), (.68, 'Chest')], .05),
         Loft((0, 1.34, -.01), (0, 1.47, .01), [(0, 0, .052, .050, .054), (.45, 0, .044, .042, .041), (1., 0, .043, .042, .040)], [(.2, 'Chest'), (.6, 'Neck')], .03),
         Loft((0, 1.39, .025), (0, 1.62, .015), [(0, 0, .052, .018, .030), (.2, .0, .085, .052, .046), (.5, 0, .098, .097, .072), (.8, 0, .08, .09, .068), (1., 0, .03, .03, .03)], 'Head', .02)]
    for s, sd in ((1, 'L'), (-1, 'R')):
        def seg(a, b, rows, bone, k): P.append(Loft(np.array(a) * [s, 1, 1], np.array(b) * [s, 1, 1], rows, bone + '.' + sd, k))
        seg((.085, .86, 0), (.085, .45, .005), [(0, 0, .085, .10, .080), (.4, 0, .080, .078, .072), (.85, 0, .056, .054, .052), (1., 0, .054, .050, .050)], 'Thigh', .04)
        seg((.085, .46, .005), (.085, .07, -.02), [(0, 0, .052, .05, .050), (.3, 0, .046, .060, .050), (.75, 0, .036, .038, .036), (1., 0, .038, .042, .036)], 'Shin', .03)
        seg((.085, .045, -.065), (.085, .035, .15), [(0, 0, .035, .035, .030), (.3, 0, .045, .035, .035), (.7, 0, .032, .028, .040), (1., -.01, .015, .018, .025)], 'Foot', .03)
        seg((.150, 1.325, -.005), (.215, 1.07, -.005), [(0, 0, .060, .060, .058), (.5, 0, .054, .054, .050), (1., 0, .044, .044, .044)], 'UpperArm', .04)
        seg((.215, 1.08, -.005), (.235, .85, .01), [(0, 0, .043, .043, .043), (.4, 0, .043, .043, .040), (.93, 0, .029, .029, .029), (1., 0, .024, .024, .026)], 'ForeArm', .03)
        seg((.235, .855, .01), (.235, .76, .03), [(0, 0, .024, .026, .022), (.5, 0, .036, .034, .026), (1., 0, .024, .024, .020)], 'Hand', .02)
    return P
def face_prims(P):      # 臉部細節只用來取形，不佔骨骼
    q = [Loft((0, 1.424, .030), (0, 1.62, .015), [(0, 0, .03, .056, .013), (.08, 0, .05, .074, .032), (.22, 0, .075, .087, .054), (.42, 0, .09, .096, .070), (.62, 0, .098, .100, .076), (.85, 0, .08, .089, .067), (1., 0, .03, .03, .03)], 'Head', .02)]      # 鵝蛋臉
    def dot(x, y, z, r, k, h=0., rz=None): q.append(Loft((x, y - .004 - h, z), (x, y + .004 + h, z), [(0, 0, rz or r, rz or r, r), (1., 0, rz or r, rz or r, r)], 'Head', k))
    q.append(Loft((0, 1.505, .112), (0, 1.489, .1205), [(0, 0, .005, .008, .005), (1., 0, .0045, .006, .005)], 'Head', .016))      # 小巧的鼻尖
    dot(0, 1.431, .082, .008, .02)      # 尖下巴
    return q
def build(tris=1900):
    P = prims(); V, N, F = polygonize(P, (0, -.02, -.16), (.32, 1.70, .20), .0085, tris); W = skin(P, V, NAMES, .015); m = Mesh(NAMES); A = ao(P, V, N)
    mid = np.abs(V[:, 0]) < .008
    for a, n in enumerate(NAMES):
        if n.endswith('.L'): b = NAMES.index(n[:-2] + '.R'); t = (W[mid, a] + W[mid, b]) / 2; W[mid, a] = W[mid, b] = t
    D = np.stack([q.dist(V) for q in P], 1); own = np.argmin(D, 1); c = V[F].mean(1); of = np.array([np.bincount(o).argmax() for o in own[F]])
    lim = (of - 3) % 6; body = of >= 3; pt = np.zeros(len(F), int); y = c[:, 1]
    pt[of == 0] = 0; pt[of == 1] = 0; pt[of == 2] = 4
    pt[body & (lim == 0)] = 2; pt[body & (lim == 1)] = 2; pt[body & (lim == 2)] = 3
    pt[body & ((lim == 3) | (lim == 4))] = 1; pt[body & (lim == 5)] = 7
    ang = np.arctan2(V[:, 0], V[:, 2]) / np.pi; c0 = np.array([0, 1.52, .02]); dc = c - c0; el = np.arctan2(dc[:, 1], np.hypot(dc[:, 0], dc[:, 2])); az = np.abs(np.arctan2(dc[:, 0], dc[:, 2]))
    pt[(of == 2) & (((az < 1.2) & (el > -.55) & (el < .25)) | (el > .35))] = -1      # 由臉與帽蓋住，不必畫
    for p in range(8):
        if (pt == p).any():
            u, inv = np.unique(F[pt == p], return_inverse=True); vt = (V[u, 1] - .93) / .45 if p != 1 else (V[u, 1] - .85) / .47
            m.add(V[u], N[u], inv.reshape(-1, 3), W[u], p, np.stack([ang[u], vt], 1), ao=A[u])
    # 帽（帽殼 + 帽簷）、護目鏡
    hd = P[2:3]
    def patch(a0, a1, e0, e1, na, ne, off, part, brim=False):
        a, e = np.meshgrid(np.linspace(a0, a1, na), np.linspace(e0, e1, ne), indexing='ij'); a = a.ravel(); e = e.ravel()
        if e0 == -.18: q = np.clip((np.abs(a - np.pi) - 1.45) / .75, 0, 1); e = e1 + (e - e1) * (1 - .62 * q * q * (3 - 2 * q))      # 帽側往臉的方向收高
        d = np.stack([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)], 1); X = drape(hd, np.tile(c0, (len(a), 1)), d, off, .3); n = d.copy()
        if brim: X = c0 + d * np.linalg.norm(X - c0, axis=1, keepdims=True); X[:, 2] += np.where(e < .16, .045, 0) * np.cos(a); n = d + [0, .6, 0]; n /= np.linalg.norm(n, axis=1, keepdims=True)
        m.add(X, n, orient(X, grid_faces(na, ne), n), m.rigid(len(X), 'Head'), part, np.stack([a / np.pi, e / 1.6], 1))
    patch(-np.pi, np.pi, .22, np.pi / 2, 25, 8, .022, 5);
    patch(.95, 2 * np.pi - .95, -.18, .22, 17, 3, .022, 5); patch(-1.0, 1.0, .10, .24, 13, 3, .024, 5, True)
    patch(-1.02, 1.02, -.36, .10, 15, 5, .0225, 6); patch(-.80, .80, .40, .66, 13, 4, .034, 10)
    patch(.98, 2 * np.pi - .98, -.16, -.07, 17, 2, .0255, 11); patch(.78, 2 * np.pi - .78, .47, .56, 17, 2, .0245, 12)
    # 臉：中央較密的格子，五官形狀取自 face_prims，顏色由著色器畫
    fp = face_prims(P); u = np.linspace(-1, 1, 25); a, e = np.meshgrid(1.62 * np.sign(u) * np.abs(u) ** 1.45, np.concatenate([np.linspace(-1.3, -.62, 6), np.linspace(-.55, .10, 13), [.24]]), indexing='ij'); a = a.ravel(); e = e.ravel()
    d = np.stack([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)], 1); X = drape(fp, np.tile(c0, (len(a), 1)), d, .0022, .3); n = grad(fp, X, .008) * .25 + grad(hd, X) * .75 + [0, .15, .1]; n /= np.linalg.norm(n, axis=1, keepdims=True)      # 法線取柔和，臉上只留大塊明暗
    m.add(X, n, orient(X, grid_faces(25, 20), n), m.rigid(len(X), 'Head'), 9, np.stack([X[:, 0], X[:, 1] - 1.5], 1) * 10, ao=.4 + .6 * ao(P, X, n))
    # 帽頂扣、下巴帶
    la, lo = np.meshgrid(np.linspace(0, np.pi / 2, 3), np.linspace(0, 2 * np.pi, 9), indexing='ij'); la = la.ravel(); lo = lo.ravel(); d = np.stack([np.sin(la) * np.cos(lo), np.cos(la), np.sin(la) * np.sin(lo)], 1); top = drape(hd, c0[None], np.array([[0, 1., 0]]), .020, .3)[0]
    X = top + d * [.011, .007, .011]; m.add(X, d, orient(X, grid_faces(3, 9), d), m.rigid(len(X), 'Head'), 5, np.tile([.5, 1.], (len(X), 1)))
    th = np.linspace(-1.95, 1.95, 17); z = np.repeat([.034, .046], 17); th = np.tile(th, 2); O = np.stack([th * 0, th * 0 + 1.475, z + .030 * np.cos(th / 1.3)], 1); d = np.stack([np.sin(th), -np.cos(th), th * 0], 1); X = drape(fp, O, d, .0032, .3); n = grad(fp, X)
    m.add(X, n, orient(X, grid_faces(2, 17), n), m.rigid(len(X), 'Head'), 13)
    # 頭髮：帽簷下的瀏海、鬢髮、後頸短髮；馬尾往後飄
    def hair(C, w, part, u0, thick=.004, cen=np.array([0, 1.50, .01])):
        C = np.array(C, float); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); R = C - cen; R[:, 1] *= .3; R -= T * (R * T).sum(1, keepdims=True); R /= np.linalg.norm(R, axis=1, keepdims=True); Bn = np.cross(T, R); k = len(C); X = []; Nn = []; uv = []
        for i in range(k):
            for e in (-1, 0, 1): X.append(C[i] + Bn[i] * e * w[i] / 2 + R[i] * thick * (e == 0) * min(w[i] / max(w) * 1.3, 1)); q = R[i] + Bn[i] * e * .6; Nn.append(q / np.linalg.norm(q)); uv.append((u0 + e * .5, i / (k - 1)))
        X = np.array(X); Nn = np.array(Nn); m.add(X, Nn, orient(X, grid_faces(k, 3), Nn), m.rigid(len(X), 'Head'), part, np.array(uv), ao=np.repeat(np.linspace(.75, 1, k), 3))
    def on(a, y, off): d = np.array([[np.sin(a), 0, np.cos(a)]]); return drape(fp, np.array([[0, y, .02]]), d, off, .3)[0]
    for i, (a0, a1, y1, wd) in enumerate([(-.98, -1.10, 1.488, .026), (-.66, -.80, 1.512, .027), (-.34, -.50, 1.507, .027), (-.05, -.20, 1.516, .025), (.20, .05, 1.505, .024), (.46, .52, 1.514, .027), (.74, .84, 1.508, .027), (1.00, 1.12, 1.486, .026)]):
        q = np.linspace(0, 1, 5); hair([on(a0 + (a1 - a0) * t ** 1.4, 1.543 + (y1 - 1.543) * t, .0025 + .0095 * np.sin(min(t * 2.2, 1.9)) - .004 * t + .001 * (i % 2)) for t in q], np.array([1., 1.05, .9, .58, .05]) * wd, 14, i * 1.7)
    for s in (1, -1):
        for i, (a0, a1, y1, wd) in enumerate([(1.22, 1.12, 1.448, .024), (1.50, 1.44, 1.462, .030)]): q = np.linspace(0, 1, 5); hair([on(s * (a0 + (a1 - a0) * t), 1.540 + (y1 - 1.540) * t, .003 + .010 * np.sin(min(t * 2.2, 1.9)) - .004 * t) for t in q], np.array([1., 1.05, .95, .65, .05]) * wd, 14, 20 + i * 1.7)
    for i in range(9): a = np.pi + (i - 4) * .33; y1 = 1.435 + .012 * (i % 2) + .006 * abs(i - 4); hair([on(a, 1.528 + (y1 - 1.528) * t, .004 + .011 * np.sin(min(t * 2., 1.7))) for t in np.linspace(0, 1, 4)], np.array([1., 1.05, .85, .08]) * .046, 14, 30 + i * 1.7)
    for i in range(7):
        th = (i / 7) * 2 * np.pi; c = np.array([np.cos(th) * .026, np.sin(th) * .020, 0]); pts = [np.array(p) + c * k for p, k in (((0, 1.490, -.085), .35), ((0, 1.488, -.118), .75), ((0, 1.462, -.158), 1.05), ((0, 1.418, -.188), 1.05), ((0, 1.365, -.205), .75), ((0, 1.315 + .012 * (i % 3), -.212), .15))]
        C = np.array(pts); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); R = np.tile(c / np.linalg.norm(c), (6, 1)); R -= T * (R * T).sum(1, keepdims=True); R /= np.linalg.norm(R, axis=1, keepdims=True); Bn = np.cross(T, R); w = np.array([.016, .028, .034, .033, .024, .003]); X = []; Nn = []; uv = []
        for k in range(6):
            for e in (-1, 1): X.append(C[k] + Bn[k] * e * w[k] / 2); q = R[k] + Bn[k] * e * .5; Nn.append(q / np.linalg.norm(q)); uv.append((50 + i * 1.7 + e * .5, k / 5))
        X = np.array(X); Nn = np.array(Nn); m.add(X, Nn, orient(X, grid_faces(6, 2), Nn), m.rigid(12, 'Head'), 15, np.array(uv))
    # 鞭
    a = np.array([-.235, .84, .03]); b = np.array([-.235, .28, .03]); th = np.arange(4) * np.pi / 2; ring = np.stack([np.cos(th), 0 * th, np.sin(th)], 1)
    X = np.concatenate([a + ring * .008, b + ring * .006, b + [0, -.09, 0] + ring * [.004, 0, .016]]); n = np.tile(ring, (3, 1)); i = np.arange(12).reshape(3, 4)
    F2 = [t for r in range(2) for k in range(4) for t in ((i[r, k], i[r, (k + 1) % 4], i[r + 1, (k + 1) % 4]), (i[r, k], i[r + 1, (k + 1) % 4], i[r + 1, k]))]
    m.add(X, n, orient(X, F2, n), m.rigid(12, 'Whip'), 8); M = m.done()
    k = M['W'][:, [NAMES.index('Head')]]; c = np.array([0, 1.415, .01]); M['V'] = M['V'] + (M['V'] - c) * .14 * k; return M      # 頭略大，臉在手機上才看得清楚

# ---- 動作 ----
def qm(a, b):
    ax, ay, az, aw = np.moveaxis(a, -1, 0); bx, by, bz, bw = np.moveaxis(b, -1, 0)
    return np.stack([aw * bx + ax * bw + ay * bz - az * by, aw * by - ax * bz + ay * bw + az * bx, aw * bz + ax * by - ay * bx + az * bw, aw * bw - ax * bx - ay * by - az * bz], -1)
def qc(q): return q * [-1, -1, -1, 1]
def qv(q, v): u = q[..., :3]; t = 2 * np.cross(u, v); return v + q[..., 3:] * t + np.cross(u, t)
def ax(a, i): q = np.zeros((len(a), 4)); q[:, i] = np.sin(a / 2); q[:, 3] = np.cos(a / 2); return q
def frame(d, pole):
    """靜止時指向 -Y、彎曲面朝 +Z 的骨骼 → 指向 d、彎曲面朝 pole"""
    y = -d / np.linalg.norm(d, axis=1, keepdims=True); z = pole - (pole * y).sum(1, keepdims=True) * y; z /= np.linalg.norm(z, axis=1, keepdims=True); x = np.cross(y, z)
    from scipy.spatial.transform import Rotation; return Rotation.from_matrix(np.stack([x, y, z], -1)).as_quat()
def two(a, t, l1, l2, pole):
    d = t - a; L = np.linalg.norm(d, axis=1, keepdims=True); D = np.minimum(L, (l1 + l2) * .999); d = d / L; p = pole - (pole * d).sum(1, keepdims=True) * d; p /= np.linalg.norm(p, axis=1, keepdims=True)
    c = (l1 ** 2 + D ** 2 - l2 ** 2) / (2 * l1 * D); return a + d * l1 * c + p * l1 * np.sqrt(np.maximum(1 - c * c, 0)), a + d * D
def ride(g, hip, lean, hand, push=0., rein=0., damp=.45, low=1., whip=None, calm=None, post=0.):
    """g: 馬的步態（取胸背位置）；hip/hand: 相對座標；push: 推騎幅度；low: 1 = 前傾蹲姿"""
    N, P_ = H.N, H.PH; sp = g.spine(); one = np.ones(N); C = {}; T = np.tile(np.array([np.array(q) - (np.array(JOINTS[p][2]) if p >= 0 else 0) for _, p, q in JOINTS]), (N, 1, 1)).astype(float)
    def on(bone, pt, g=g, sp=sp):  # 馬骨上的點（世界）
        w = sp[bone] + H.rx(np.tile((np.array(pt) - HP[bone])[1:], (N, 1)), g.a[bone]); return np.stack([one * pt[0], w[:, 0], w[:, 1]], 1)
    base = on('Chest', (0, hip[0], hip[1])); ref = base if calm is None else on('Chest', (0, hip[0], hip[1]), calm, calm.spine()); m = ref.mean(0); hp = m + (ref - m) * damp + (base - ref) * .85  # calm: 沒踉蹌時的馬
    w = np.cos(H.TAU * (P_ - .52)); hp[:, 2] += .03 * push * w; hp[:, 1] -= .012 * push * w; po = post * (.5 - .5 * np.cos(H.TAU * (P_ - .22))); hp[:, 1] += po; hp[:, 2] += po * .55  # post: 快步時每步起坐一次
    G = {'Root': ax(0 * one, 0), 'Hips': ax(lean * one - .10 * low + .06 * push * w, 0), 'Spine': ax(lean * one + .04 * push * w, 0), 'Chest': ax(lean * one + .10 * low + .08 * push * w, 0)}
    hl = lean * .30; G['Neck'] = ax(hl * one + .25 * low, 0); G['Head'] = ax(hl * one * .3 + .03 * push * w, 0)
    X = {'Root': np.zeros((N, 3)), 'Hips': hp}
    for n in ('Spine', 'Chest', 'Neck', 'Head'): par = J[NAMES.index(n)][1]; X[n] = X[par] + qv(G[par], np.tile(POS[n] - POS[par], (N, 1)))
    for sd, s in (('L', 1), ('R', -1)):
        th = X['Hips'] + qv(G['Hips'], np.tile(POS['Thigh.' + sd] - POS['Hips'], (N, 1))); ank = on('Chest', (.285 * s if low else .31 * s, 1.13 if low else .98, .10 if low else .20))
        kn, an = two(th, ank, .39, .376, np.tile([(.30 if low else .75) * s, .25, 1.], (N, 1))); G['Thigh.' + sd] = frame(kn - th, np.tile([.25 * s, .4, 1.], (N, 1))); G['Shin.' + sd] = frame(an - kn, np.tile([0., .2, 1.], (N, 1))); G['Foot.' + sd] = ax(.12 * one, 0)
        sh = X['Chest'] + qv(G['Chest'], np.tile(POS['UpperArm.' + sd] - POS['Chest'], (N, 1))); hn = on('Neck1', (.075 * s, hand[0], hand[1])); hn[:, 2] += .055 * push * w - rein; hn[:, 1] += rein * .3
        pole = np.tile([.75 * s, -.6, -.5], (N, 1))
        if whip is not None and sd == 'R':
            for f in range(N): hn[f] = whip(P_[f], sh[f], hn[f])
        el, hh = two(sh, hn, .255, .232, pole); G['UpperArm.' + sd] = frame(el - sh, -pole); G['ForeArm.' + sd] = frame(hh - el, -pole); G['Hand.' + sd] = qm(ax(-.35 * one, 0), G['ForeArm.' + sd])
        G['Hand.' + sd] = frame(np.tile([-.15 * s, -.45, .8], (N, 1)), np.tile([0, .8, .45], (N, 1))) if not (whip and sd == 'R') else G['ForeArm.' + sd]
    G['Whip'] = qm(ax(1.9 * one, 0), ax(-.35 * one, 2)) if whip is None else qm(ax(-1.2 * one, 0), G['ForeArm.R'])
    Q = np.zeros((N + 1, len(J), 4))
    for i, (n, p, _) in enumerate(JOINTS): q = G[n] if p < 0 else qm(qc(G[NAMES[p]]), G[n]); Q[:, i] = np.r_[q, q[:1]]
    T[:, 1] = hp - 0; return H.SEC, Q, np.r_[T, T[:1]]
def unseat():
    """往左前方拋出 → 翻一圈 → 側躺 → 自己坐起來。前進位移由 HorseVisual 處理。"""
    t = times(4.4)
    def limb(ns, axes, par, pts, e): return Chain([(n, POS[n] - POS[p], a) for n, p, a in zip(ns, [par] + ns[:-1], axes)], pts, e)
    z0 = np.zeros(3); A = {}; G = {}
    for sd in 'LR':
        A[sd] = limb(['UpperArm.' + sd, 'ForeArm.' + sd], ['zx', 'x'], 'Chest', [(1, z0, .05), (1, np.array([0, -.25, .01]), .04), (1, np.array([0, -.32, .02]), .03)], (1, z0))
        G[sd] = limb(['Thigh.' + sd, 'Shin.' + sd, 'Foot.' + sd], ['zx', 'x', 'x'], 'Hips', [(1, z0, .06), (2, z0, .045), (2, np.array([0, -.06, -.05]), .01), (2, np.array([0, -.05, .16]), .01)], (2, z0))
    P2 = 2 * np.pi
    pit = track(t, (0, 1.36), (.18, 1.55), (.38, 2.3), (.58, 3.3), (.80, 4.7), (1.0, 5.9), (1.2, P2 + .1), (2.4, P2 + .1), (3.4, P2 + .22), (4.4, P2 + .18)); side = track(t, (0, 0), (.4, -.12), (.85, -.35), (1.12, -1.40), (1.3, -1.60), (1.5, -1.52), (2.3, -1.52), (3.2, 0), (4.4, 0))
    curl = track(t, (0, .06), (.35, .05), (.6, .42), (1.0, .40), (1.4, .22), (2.4, .22), (3.4, .18), (4.4, .15)); hd = track(t, (0, -.5), (.35, .1), (.6, .5), (1.0, .4), (1.4, .1), (2.4, .1), (3.3, -.05), (3.8, .15), (4.4, .05))
    M = R('z', side) @ R('x', pit); L = dict(Hips=M, Spine=R('x', curl), Chest=R('x', curl), Neck=R('x', hd * .5), Head=R('x', hd * .5)); W = {'Hips': (M, np.zeros((len(t), 3)))}
    for n, p in (('Spine', 'Hips'), ('Chest', 'Spine'), ('Neck', 'Chest'), ('Head', 'Neck')): W[n] = (W[p][0] @ L[n], W[p][1] + ap(W[p][0], POS[n] - POS[p]))
    pts = [('Hips', (0, -.03, -.03), .115), ('Hips', (.05, 0, 0), .10), ('Hips', (-.05, 0, 0), .10), ('Spine', (0, 0, 0), .11), ('Chest', (0, 0, 0), .11), ('Chest', (.09, .13, 0), .08), ('Chest', (-.09, .13, 0), .08), ('Head', (0, .10, .02), .125)]
    touch = np.max([r - (W[n][1] + ap(W[n][0], np.array(o)))[:, 1] for n, o, r in pts], 0)
    y = np.maximum(track(t, (0, 1.765), (.16, 1.95), (.34, 1.75), (.50, 1.10), (.60, .5), (.75, 0), (4.4, 0)), touch); pos = np.stack([track(t, (0, 0), (.5, .85), (1.1, 1.15), (4.4, 1.15)), y, track(t, (0, -.21), (.35, .25), (1., .45), (4.4, .45))], 1); W = {n: (a, p + pos) for n, (a, p) in W.items()}
    arm = [(0, [.05, -1.5, -.35]), (.30, [.25, -2.5, -.35]), (.52, [.15, -2.3, -.9]), (.68, [.1, -1.3, -2.0]), (1.05, [.2, -1.3, -1.9]), (1.4, [.1, -1.2, -1.7]), (2.3, [.1, -1.2, -1.7]), (2.8, [.3, -.6, -.9]), (3.5, [.05, -.85, -.55]), (4.4, [.05, -.85, -.55])]
    leg = lambda k: [(0, [.35, -1.9, 1.5, .3]), (.30, [.2, -.5 - k, .9, .5]), (.62, [.1, -1.7, 2.0, .4]), (.85, [.12, -1.8, 2.0, .3]), (1.1, [.15, -.9 + k, 1.2, .3]), (1.4, [.05, -1.1 + k, 1.3 - k, .3]), (2.3, [.05, -1.1 + k, 1.3 - k, .3]), (3.3, [.12, -1.95 + k * .4, 1.75, .2]), (4.4, [.12, -1.95 + k * .4, 1.75, .2])]
    for sd, s, k in (('L', 1, 0), ('R', -1, .3)):
        f = lambda K: [(a, [v[0] * s] + v[1:]) for a, v in K]
        L |= A[sd].local(A[sd].solve(*W['Chest'], tracks(t, f(arm)))); L |= G[sd].local(G[sd].solve(*W['Hips'], tracks(t, f(leg(k)))))
        L['Hand.' + sd] = np.tile(np.eye(3), (len(t), 1, 1))
    return pack(t, JOINTS, L, 'Hips', pos)
def clips():
    g = H.gallop(*H.STRIDES['std']); wk = H.walk(); idl = H.idle()
    def strike(p, sh, h):  # 向後揮鞭，打擊點對齊推騎節奏
        k = np.exp(-((p - .55 + .5) % 1 - .5) ** 2 / .012); up = sh + [-.16, .16, -.02]; dn = sh + [-.20, -.22, -.30]; return up * (1 - k) + dn * k
    def cheer(p, sh, h):  # 右手高舉鞭子，隨步伐上下揮
        return sh + [-.14, .40 + .05 * np.cos(H.TAU * (p - .1)), .10 + .06 * np.cos(H.TAU * (p - .3))]
    def wave(p, sh, h):   # 舉手向看台揮動，一段兩次
        return sh + [-.17 - .13 * np.sin(2 * H.TAU * p), .42 - .03 * np.cos(4 * H.TAU * p), .05]
    def tip(p, sh, h):    # 手扶帽緣致意，再往外一揮
        e = np.clip(np.interp(p, [0, .16, .52, .68, .84, 1.], [0, 1, 1, .25, 0, 0]), 0, 1); o = np.exp(-((p - .72) / .10) ** 2); return (sh + [-.10, -.10, .30]) * (1 - e) + (sh + [.085, .235, .17]) * e + np.array([-.10, .22, .06]) * o
    H.cycles(2); D = H.STRIDES['std']; b = lambda *a: H.bump(*a)
    st = ride(H.stumble(*D), (1.765, -.21), 1.36 + .16 * b(.62, .35, .4) - .42 * b(1.08, .4, .8), (1.545, .74), calm=H.gallop(*D)); H.cycles(1)
    H.cycles(3); b = H.bump
    jp = ride(H.jump(*D), (1.775, -.21), 1.36 + .10 * b(1.15, .4, .35) - .50 * b(1.72, .35, .7), (1.555, .78), calm=H.gallop(*D))
    # 出閘：坐姿 → 前撲蹲姿，兩種騎姿以同一匹馬的動作混合
    H.cycles(6); g0 = H.start(); A = ride(g0, (1.66, -.06), .10, (1.57, .56), damp=1., low=0); B = ride(g0, (1.765, -.21), 1.36, (1.545, .74), calm=H.gallop(*H.STRIDES['xquick']))
    n = 60 * H.KS + 1; e = np.clip((np.arange(n) / 60 - .02) / .55, 0, 1); e = e * e * (3 - 2 * e); qa, qb = A[1][:n], B[1][:n]; qb = qb * np.where((qa * qb).sum(-1, keepdims=True) < 0, -1, 1)
    q = qa + (qb - qa) * e[:, None, None]; q /= np.linalg.norm(q, axis=-1, keepdims=True); go = (2. * H.KS, q, A[2][:n] + (B[2][:n] - A[2][:n]) * e[:, None, None]); H.cycles(1)
    fl = unseat(); print('unseat 最低頂點（不含鞭與馬尾）%.0f mm' % (skinned_low(fl, JOINTS, MESH, np.where((MESH['W'][:, NAMES.index('Whip')] < .5) & (np.abs(MESH['col'][:, 0] * 25.5 - 15) > .4))[0]).min() * 1000))
    return {'ride_stumble': st, 'ride_jump': jp, 'ride_start': go, 'unseat_L': fl, 'unseat_R': mirror(fl, JOINTS), 'ride_cruise-loop': ride(g, (1.765, -.21), 1.36, (1.545, .74)), 'ride_push-loop': ride(g, (1.735, -.19), 1.42, (1.54, .82), 1.),
        'ride_whip-loop': ride(g, (1.74, -.19), 1.38, (1.54, .80), .7, whip=strike), 'ride_restrain-loop': ride(g, (1.76, -.32), .80, (1.60, .68), 0, .16),
        'ride_celebrate-loop': ride(g, (1.80, -.20), .42, (1.60, .52), 0, .04, whip=cheer),
        'ride_walk-loop': ride(wk, (1.66, -.06), .14, (1.57, .56), damp=.9, low=0), 'ride_trot-loop': ride(H.trot(), (1.68, -.08), .26, (1.60, .58), damp=.7, low=0, post=.11), 'ride_canter-loop': ride(H.canter(), (1.745, -.20), .92, (1.575, .64), damp=.55, low=.8), 'ride_tall-loop': ride(H.canter(), (1.715, -.12), .22, (1.575, .58), damp=.6, low=.25), 'ride_wave-loop': ride(idl, (1.66, -.06), .10, (1.57, .56), damp=1., low=0, whip=wave), 'ride_tip-loop': ride(idl, (1.66, -.06), .10, (1.57, .56), damp=1., low=0, whip=tip),
        'ride_idle-loop': ride(idl, (1.66, -.06), .10, (1.57, .56), damp=1., low=0)}
if __name__ == '__main__':
    M = MESH = build(); print('騎師：頂點', len(M['V']), '三角面', len(M['F']), '骨骼', len(J)); write(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../horse/jockey.glb'), 'Jockey', JOINTS, M, clips())
