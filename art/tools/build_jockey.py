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
          ('UpperArm.' + sd, 'Chest', (.138 * s, 1.308, -.005)), ('ForeArm.' + sd, 'UpperArm.' + sd, (.196 * s, 1.07, -.005)), ('Hand.' + sd, 'ForeArm.' + sd, (.222 * s, .84, .01))]
J.append(('Whip', 'Hand.R', (-.222, .80, .03)))
NAMES = [j[0] for j in J]; JOINTS = [(n, NAMES.index(p) if p else -1, q) for n, p, q in J]; POS = {n: np.array(q, float) for n, _, q in J}
# 分區：0 勝負服 1 袖 2 褲 3 靴 4 膚 5 帽 6 護目鏡（戴上）7 手套 8 鞭 9 臉 10 護目鏡（推到帽上）11、12 各自的鬆緊帶 13 瀏海 14 頭髮 15 馬尾 16 立領 17 金屬邊 18 緞帶 19 領巾 20 胸針 21 袖口 22 長鬢髮 23 外套下擺
def smooth(V, F, seam=()):      # 依面積平均的頂點法線；seam 為位置重疊、法線要合併的頂點對
    n = np.zeros_like(V); c = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    for k in range(3): np.add.at(n, F[:, k], c)
    for a, b in seam: q = n[a] + n[b]; n[a] = q; n[b] = q
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
def build():
    """規則佈線：每個部位都是一圈一圈的四邊形，關節處加圈，部位之間以衣物邊緣遮接縫。"""
    m = Mesh(NAMES)
    def W(ws): w = np.zeros(len(NAMES)); [w.__setitem__(NAMES.index(b), v) for b, v in ws.items()]; return w
    def tube(rings, part, seg=14, axis='y', caps=(False, False), a0=-np.pi, a1=np.pi, p=2., ao=None, uvy=None):
        """rings: (中心, 左右半徑, 前半徑, 後半徑, 骨骼權重)。axis 為管子的走向"""
        R = [list(r) for r in rings]
        if caps[0]: r = R[0]; R.insert(0, [r[0], 1e-4, 1e-4, 1e-4, r[4]])
        if caps[1]: r = R[-1]; R.append([r[0], 1e-4, 1e-4, 1e-4, r[4]])
        k = len(R); a = np.linspace(a0, a1, seg + 1); X = []; Wt = []; uv = []
        for i, (c, rx, f, b, w) in enumerate(R):
            s, q = np.sin(a), np.cos(a); s = np.sign(s) * np.abs(s) ** (2 / p); q = np.sign(q) * np.abs(q) ** (2 / p); rz = np.where(q > 0, f, b); c = np.array(c, float)
            P = np.stack([s * rx, s * 0, q * rz], 1) if axis == 'y' else np.stack([s * rx, q * rz, s * 0], 1); X.append(c + P); Wt.append(np.tile(W(w), (seg + 1, 1))); uv.append(np.stack([a / np.pi, np.full(seg + 1, (c[1] if uvy is None else uvy[min(i, len(uvy) - 1)]))], 1))
        X = np.concatenate(X); F = grid_faces(k, seg + 1); out = X - np.repeat([np.array(r[0], float) for r in R], seg + 1, 0); idx = np.arange(k * (seg + 1)).reshape(k, seg + 1)
        for on, i, j in ((caps[0], 0, 2), (caps[1], k - 1, k - 3)):      # 封口面朝管子末端，否則正反面會隨機，描邊會從封口透出來
            if on: e = np.array(R[i][0], float) - np.array(R[j][0], float); out[idx[i]] += e / np.linalg.norm(e)
        F = orient(X, F, out + 1e-9)
        n = smooth(X, F, [(idx[i, 0], idx[i, -1]) for i in range(k)] if a1 - a0 > 6.2 else ())
        for i, on in ((0, caps[0]), (k - 1, caps[1])):
            if on: q = n[idx[i]].mean(0); n[idx[i]] = q / np.linalg.norm(q)
        A = np.ones(len(X)) if ao is None else np.repeat(np.interp(np.arange(k), np.arange(len(ao)), ao), seg + 1); m.add(X, n, F, np.concatenate(Wt), part, np.concatenate(uv), ao=A); return X
    mix = lambda a, b, t: {a: 1 - t, b: t} if 0 < t < 1 else ({a: 1.} if t <= 0 else {b: 1.})
    # ---- 軀幹：收腰、挺胸、斜肩
    sy = lambda y: (y - .93) / .45
    tr = [(.905, .086, .080, .092), (.945, .078, .071, .077), (.980, .0735, .067, .069), (1.015, .0745, .069, .068), (1.06, .081, .075, .073), (1.11, .090, .083, .080), (1.16, .098, .091, .085), (1.21, .104, .094, .088), (1.255, .114, .089, .089), (1.290, .122, .079, .083), (1.318, .116, .067, .073), (1.342, .086, .055, .062), (1.366, .050, .046, .051), (1.380, .0395, .040, .042)]
    def tw(y): return mix('Hips', 'Spine', (y - .93) / .08) if y < 1.02 else mix('Spine', 'Chest', (y - 1.07) / .13)
    tube([((0, y, -.004 + .006 * np.sin((y - .9) * 5)), x, f, b, tw(y)) for y, x, f, b in tr], 0, 26, p=2.15, uvy=[sy(y) for y, *_ in tr])
    # ---- 骨盆與褲子
    tube([((0, y, -.004), x, f, b, {'Hips': 1.}) for y, x, f, b in ((.955, .078, .070, .076), (.915, .088, .078, .090), (.875, .096, .082, .100), (.835, .097, .078, .100), (.800, .084, .064, .086), (.782, .050, .040, .055))], 2, 22, p=2.2, caps=(False, True))
    for s, sd in ((1, 'L'), (-1, 'R')):
        T, Sn, Ft, UA, FA, Ha = [b + '.' + sd for b in ('Thigh', 'Shin', 'Foot', 'UpperArm', 'ForeArm', 'Hand')]; x = .085 * s
        lg = [(.885, .040, .044, .052, {'Hips': .85, T: .15}), (.862, .054, .064, .072, {'Hips': .55, T: .45}), (.825, .061, .070, .076, {'Hips': .22, T: .78}), (.77, .061, .068, .072, {T: 1.}), (.70, .058, .065, .066, {T: 1.}), (.62, .057, .061, .060, {T: 1.}), (.55, .050, .054, .052, {T: 1.}), (.50, .046, .051, .047, {T: .88, Sn: .12}), (.465, .0445, .051, .044, {T: .60, Sn: .40}), (.435, .043, .047, .044, {T: .25, Sn: .75}), (.40, .041, .043, .046, {Sn: 1.})]
        tube([((x * (1 - .16 * np.clip((y - .60) / .25, 0, 1)), y, .002), r, f, b, w) for y, r, f, b, w in lg], 2, 16, caps=(True, False))
        # 靴：筒口外翻、腿肚、腳踝、鞋跟
        bt = [(.418, .0455, .047, .049), (.424, .0500, .051, .054), (.402, .0505, .051, .055), (.396, .0465, .047, .051), (.34, .0450, .043, .054), (.28, .0415, .040, .050), (.20, .0345, .035, .040), (.14, .0310, .033, .034), (.095, .0320, .038, .036), (.060, .0330, .046, .040)]
        tube([((x, y, .004 - .024 * np.clip((.42 - y) / .33, 0, 1)), r, f, b, {Sn: 1.} if y > .11 else mix(Sn, Ft, .5 if y > .08 else 1.)) for y, r, f, b in bt], 3, 16, uvy=[0, 0, .10, .115, .3, .45, .65, .8, .92, 1.])
        ft = [(-.066, .024, .036, .030), (-.050, .031, .048, .040), (-.010, .032, .056, .044), (.040, .034, .044, .044), (.085, .036, .030, .042), (.125, .030, .022, .040), (.152, .018, .014, .034)]
        tube([((x, .046, z), r, u, d, {Ft: 1.}) for z, r, u, d in ft], 3, 12, 'z', (True, True), p=2.4, uvy=[1.05] * 9)
        # ---- 袖：肩球以關節為中心，抬手時不變形
        J0 = np.array([.135 * s, 1.304, -.004]); E = np.array([.196 * s, 1.07, -.005]); H = np.array([.2215 * s, .845, .009]); d0 = (E - J0) / np.linalg.norm(E - J0); uvs = []; rg = []
        for th in (-1.25, -.85, -.40): rg.append((J0 + d0 * .038 * np.sin(th), .038 * np.cos(th), .040 * np.cos(th), .040 * np.cos(th), {UA: .45, 'Chest': .55} if th < -.6 else {UA: .7, 'Chest': .3})); uvs.append(sy(1.36) + .03)
        for t, r, w in ((.02, .0390, {UA: .85, 'Chest': .15}), (.16, .0378, {UA: 1.}), (.32, .0360, {UA: 1.}), (.52, .0345, {UA: 1.}), (.74, .0338, {UA: 1.}), (.89, .0335, {UA: .85, FA: .15}), (1., .0332, {UA: .5, FA: .5})): c = J0 + (E - J0) * t; rg.append((c, r, r, r, w)); uvs.append((c[1] - .85) / .47)
        for t, r, w in ((.10, .0332, {UA: .15, FA: .85}), (.26, .0335, {FA: 1.}), (.50, .0312, {FA: 1.}), (.76, .0285, {FA: 1.}), (.95, .0255, {FA: 1.})): c = E + (H - E) * t; rg.append((c, r, r, r, w)); uvs.append((c[1] - .85) / .47)
        tube(rg, 1, 14, caps=(True, False), uvy=[uvs[0]] + uvs)
        # 肩章：貼在肩球上的硬片
        c = J0 + [0, .003, 0]; aa, ee = np.meshgrid(np.linspace(-1.0, 1.0, 9), np.linspace(.15, 1.25, 5), indexing='ij'); aa = aa.ravel(); ee = ee.ravel(); d = np.stack([s * np.cos(aa) * np.sin(ee) * 1.0, np.cos(ee), np.sin(aa) * np.sin(ee)], 1); X = c + d * [.0435, .0425, .0455]; m.add(X, d, orient(X, grid_faces(9, 5), d), np.tile(W({'Chest': .65, UA: .35}), (len(X), 1)), 24, np.stack([aa, (ee - .15) / 1.1], 1))
        # 袖口反摺
        tube([(E + (H - E) * t, r, r, r, {FA: 1.}) for t, r in ((.70, .0300), (.71, .0345), (.95, .0355), (.965, .0330), (.96, .024))], 21, 14, uvy=[0, .05, .85, 1., 1.])
        # ---- 手：手掌、四指握拳、拇指
        h = np.array([.222 * s, .84, .010]); hx = {Ha: 1.}; tube([(h + [0, .012, 0], .0180, .0200, .0190, hx), (h + [0, -.006, 0], .0175, .0205, .0195, hx), (h + [0, -.024, .003], .0165, .0255, .0225, hx), (h + [0, -.044, .005], .0155, .0275, .0240, hx), (h + [-.002 * s, -.057, .006], .0125, .0255, .0225, hx)], 7, 12, caps=(False, True), p=2.4, uvy=[0, .1, .4, .8, 1., 1.])
        def finger(pts, r):
            pts = np.array(pts); T = np.gradient(pts, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); side = np.array([0, 0, 1.]); k = len(pts); X = []; n = []
            for i in range(k):
                B = np.cross(T[i], side); B /= np.linalg.norm(B); G = np.cross(T[i], B); rr = r * (1., 1.05, 1., .92, .5)[min(i, 4)]
                for a in np.linspace(0, 2 * np.pi, 7): q = B * np.cos(a) + G * np.sin(a); X.append(pts[i] + q * rr); n.append(q)
            X = np.array(X); n = np.array(n); m.add(X, n, orient(X, grid_faces(k, 7), n), m.rigid(len(X), Ha), 7, np.tile([.5, .9], (len(X), 1)))
        for i in range(4): z = .0275 - i * .0135; l = (.95, 1.05, 1., .85)[i]; b = h + [.004 * s, -.052, z]; finger([b, b + [.001 * s, -.016 * l, 0], b + [-.010 * s, -.027 * l, 0], b + [-.023 * s, -.020 * l, 0], b + [-.024 * s, -.006, 0]], .0072)
        b = h + [-.008 * s, -.018, .024]; finger([b, b + [-.006 * s, -.012, .009], b + [-.013 * s, -.025, .008], b + [-.019 * s, -.036, .002], b + [-.021 * s, -.042, -.003]], .0078)
    # ---- 外套下擺：前短後長、前襟敞開
    CUT = (.42, 1.72, np.pi, 2 * np.pi - 1.72, 2 * np.pi - .42); HR = (0, .18, .36, .54, .70, .85, 1.)      # 四片各自擺動：左右側片與後面兩片燕尾，腰下開衩，尾端收圓
    for k in range(4):
        X = []; n = []; uv = []; Bl = []; mid = (CUT[k] + CUT[k + 1]) / 2; hw = (CUT[k + 1] - CUT[k]) / 2
        for c in np.linspace(-1, 1, 8):
            for t in HR:
                q = mid + c * hw * (1.02 - .13 * max(t - .1, 0) ** 1.5); bk = (1 - np.cos(q)) / 2; ln = (.055 + .165 * bk ** 1.8) * (1 - .16 * c ** 4); u = np.clip((mid + c * hw * .985 - np.pi) / (np.pi - .42), -1, 1); lift = .003 * (k % 2)
                Bl.append(ln * t / .4); X.append([np.sin(q) * (.0785 + lift + .062 * t ** .75), .962 - ln * t, np.cos(q) * ((.071 + .028 * t ** .8) if np.cos(q) > 0 else (.077 + lift + .052 * t ** .8)) - .004]); n.append([np.sin(q), .25, np.cos(q)]); uv.append([u, t])
        X = np.array(X); n = np.array(n); n /= np.linalg.norm(n, axis=1, keepdims=True); m.add(X, n, orient(X, grid_faces(8, 7), n), m.rigid(len(X), 'Hips'), 23, np.array(uv), b=np.array(Bl))
    # 腰帶
    tube([((0, y, -.001), .0745 + o, .068 + o, .071 + o, mix('Hips', 'Spine', .35)) for y, o in ((.952, .002), (.955, .0065), (.985, .0055), (.988, .001))], 25, 26, p=2.15, uvy=[0, .1, .9, 1.])
    # ---- 頸
    tube([((0, y, z), r, r, r * 1.05, w) for y, z, r, w in ((1.345, -.008, .036, {'Chest': 1.}), (1.385, -.006, .0325, {'Chest': .6, 'Neck': .4}), (1.42, .000, .0315, {'Neck': 1.}), (1.455, .008, .033, {'Neck': .4, 'Head': .6}), (1.49, .012, .038, {'Head': 1.}))], 4, 14, uvy=[1.1] * 5)
    # ---- 頭部：臉與頭髮都以「某高度、某角度的半徑」定義，兩者才會貼合
    from scipy.interpolate import PchipInterpolator as PI
    cc = np.array([0, 1.553, .002]); CR = np.array([.1010, .0960, .1180]); ZC = .010
    ky = [1.4165, 1.4195, 1.4275, 1.4420, 1.460, 1.478, 1.510, 1.535, 1.565, 1.600, 1.63]
    fw = PI(ky, [.0100, .0165, .0295, .0480, .0632, .0718, .0745, .0755, .0755, .072, .062])      # 臉寬：眼到下巴約為半寬的 1.3 倍，下巴收尖
    fd = PI(ky, [.076, .0815, .0845, .0855, .0880, .0895, .0890, .0910, .0905, .080, .060])      # 臉的前後：額頭圓、眼窩微凹
    ew = PI([1.38, 1.42, 1.46, 1.50, 1.54, 1.60, 1.63], [.064, .072, .080, .0850, .0885, .083, .066]); ef = PI([1.38, 1.42, 1.46, 1.50, 1.54, 1.60, 1.63], [.082, .086, .0890, .0905, .0925, .080, .060]); eb = PI([1.38, 1.42, 1.46, 1.50, 1.54, 1.60, 1.63], [.066, .080, .098, .110, .114, .100, .080])
    def sect(a, w, f, b, p=2.15):      # 水平剖面的半徑
        s, c = np.sin(a), np.cos(a); return (np.abs(s / w) ** p + np.abs(c / np.where(c > 0, f, b)) ** p) ** (-1 / p)
    def env(a, y): a = np.asarray(a, float); y = np.clip(y, 1.38, 1.63); return sect(a, ew(y), ef(y), eb(y))
    def at(a, y, r): return np.stack([np.sin(a) * r, y + 0 * r, ZC + np.cos(a) * r], -1)
    def sph(a, e): return np.stack([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)], -1)
    edge = lambda a: .06 + .21 * np.cos(a)      # 帽緣：前高後低
    def dome(a0, a1, e0, e1, na, ne, off, part, brim=0., uvt=False, face=False):
        a, t = np.meshgrid(np.linspace(a0, a1, na), np.linspace(0, 1, ne), indexing='ij'); a = a.ravel(); t = t.ravel(); f = lambda e: e(a) if callable(e) else e; e = f(e0) + (f(e1) - f(e0)) * t; d = sph(a, e)
        if face: y = 1.520 + e * .100; X = at(a, y, env(a, y) + off); n = sph(a, e * .3)
        else: X = cc + d * (CR + off); n = d / CR; n /= np.linalg.norm(n, axis=1, keepdims=True)
        if brim: q = (1 - t) * np.maximum(np.cos(a * 1.25), 0) ** .6; X[:, 2] += brim * q; X[:, 1] -= .014 * q * (1 + 1.2 * np.sin(a) ** 2); n = d * .5 + [0, 1., 0]; n /= np.linalg.norm(n, axis=1, keepdims=True)
        m.add(X, n, orient(X, grid_faces(na, ne), n), m.rigid(len(X), 'Head'), part, np.stack([a / np.pi, t if uvt else e / 1.6], 1))
    dome(-np.pi, np.pi, edge, np.pi / 2, 33, 10, 0., 5); dome(-1.2, 1.2, edge, lambda a: edge(a) + .06, 21, 4, .0012, 5, .052)
    dome(-np.pi, np.pi, lambda a: edge(a) - .004, lambda a: edge(a) + .046, 49, 3, .0034, 17)
    dome(-1.02, 1.02, -.33, .10, 17, 5, .0270, 6, uvt=True, face=True); dome(-.62, .62, .56, .85, 15, 5, .0090, 10, uvt=True)
    dome(.98, 2 * np.pi - .98, -.13, -.05, 21, 2, .0275, 11, face=True); dome(.60, 2 * np.pi - .60, .65, .74, 21, 2, .0030, 12)
    la, lo = np.meshgrid(np.linspace(0, np.pi / 2, 3), np.linspace(0, 2 * np.pi, 11), indexing='ij'); la = la.ravel(); lo = lo.ravel(); d = np.stack([np.sin(la) * np.cos(lo), np.cos(la), np.sin(la) * np.sin(lo)], 1); X = cc + [0, CR[1] - .002, 0] + d * [.011, .009, .011]; m.add(X, d, orient(X, grid_faces(3, 11), d), m.rigid(len(X), 'Head'), 17)
    # 臉：起伏取自 face_relief.npz（CC0 樣本量得的深度），套到自己的輪廓與五官位置上
    from scipy.interpolate import RegularGridInterpolator
    rel = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'face_relief.npz')); RZ = RegularGridInterpolator((rel['t'], rel['u']), rel['Z'], bounds_error=False, fill_value=None)
    CH, EY, FW = 1.4165, 1.5105, .0745; su = np.linspace(-1, 1, 37); us = np.sign(su) * np.abs(su) ** 1.15; ts = np.concatenate([np.linspace(0, .62, 15), np.linspace(.665, .72, 2), np.linspace(.78, 1.28, 11), np.linspace(1.40, 2.05, 6)]); nt = len(ts)
    y = CH + (EY - CH) * ts; tm = np.interp(ts, [0, .333, .665, 1, 2.05], [.015, .385, .645, 1, 2.0]); X = []
    for q, t0, yy in zip(ts, tm, y):
        k = np.exp(-((q - 1) / .38) ** 2); uw = us * (1 - k) + k * np.sign(us) * np.interp(np.abs(us), [0, .28, .575, .88, 1], [0, .21, .46, .76, 1]); w = float(fw(yy)); z = .0990 + FW * RZ(np.stack([np.full(37, t0), uw], 1)); x = us * w; e = z[-1]
        side = [(.86 * w, e - .046, .010), (.985 * w, e - .020, .004)]; X.append([[-a, yy + c, b] for a, b, c in side] + list(np.stack([x, np.full(37, yy), z], 1)) + [[a, yy + c, b] for a, b, c in side[::-1]])
    X = np.array(X).transpose(1, 0, 2); nu = X.shape[0]; low = X[:, :1].copy(); u1 = low * [.75, 1, 1] + [0, .004, 0]; u1[:, :, 2] -= .016; u2 = low * [.55, 1, 1] + [0, .012, 0]; u2[:, :, 2] -= .046; X = np.concatenate([u2, u1, X], 1).reshape(-1, 3); row = np.tile(np.arange(nt + 2), nu) - 2
    F = orient(X, grid_faces(nu, nt + 2), X - [0, 1.50, -.02]); ng = smooth(X, F); r = X - [0, 1.52, -.03]; n = r * [1.1, .15, 1.]; n /= np.linalg.norm(n, axis=1, keepdims=True); k = np.exp(-((X[:, 0] / .010) ** 2 + ((X[:, 1] - 1.4790) / .012) ** 2)); k = (.22 + .38 * k)[:, None]; n = n * (1 - k) + ng * k; n[row == 0] += [0, -.45, 0]; n[row < 0] = [0, -1, .1]; n /= np.linalg.norm(n, axis=1, keepdims=True)
    m.add(X, n, F, m.rigid(len(X), 'Head'), 9, np.stack([X[:, 0], X[:, 1] - 1.5], 1) * 10, g=(row < 0) * 1., ao=1.)      # 法線以平滑橢球為主、混入兩成實際起伏，陰影線乾淨但仍有立體感
    # 髮底：帽緣以下貼著頭的一層；短髮只到後頸，其餘到領口（髮型以 UV.x 每 102 為一款，見 jockey_parts.gdshaderinc）
    for k, dn in ((1, .118), (2, .160), (3, .150)):
        a, t = np.meshgrid(np.linspace(1.22, 2 * np.pi - 1.22, 21), np.linspace(0, 1, 5), indexing='ij'); a = a.ravel(); t = t.ravel(); y = 1.580 - (dn - (.055 if k > 1 else .030) * (np.cos(a) > -.35)) * t; X = at(a, y, env(a, y) - .004 + .008 * np.sin(np.pi * t)); d = sph(a, 0 * a); m.add(X, d, orient(X, grid_faces(21, 5), d), m.rigid(len(X), 'Head'), 14, np.stack([k * 102 + a * 5, .62 + t * .3], 1), ao=.3)
    # 髮束：外側圓弧、內側平的封閉曲面，尾端收尖
    RING = [(-1, 0.), (-.62, .62), (0, 1.), (.62, .62), (1, 0.), (0, -.45), (-1, 0.)]
    def tuft(C, w, part, u0, flat=.34, cen=(0, 1.50, .0), bone='Head', soft=.62, root=None):      # 頂點色 B = 離固定點的距離（0.4 公尺為 1），供飄動使用
        C = np.array(C, float); far = np.linalg.norm(C - (C[0] if root is None else np.array(root)), axis=1) / .4; s = np.linspace(0, 1, len(C)); q = np.linspace(0, 1, len(w)); w = np.interp(s, q, w); k = len(C); T = np.gradient(C, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); G = C - np.array(cen); G[:, 1] *= .25; G /= np.linalg.norm(G, axis=1, keepdims=True)
        R = G - T * (G * T).sum(1, keepdims=True); R /= np.linalg.norm(R, axis=1, keepdims=True); B = np.cross(T, R); X = []; Nn = []; uv = []
        for i in range(k):
            for b, o in RING: X.append(C[i] + B[i] * b * w[i] / 2 + R[i] * o * w[i] * flat); z = B[i] * b * .75 + R[i] * (o + .05); sf = soft if o > 0 else .15; z = z / np.linalg.norm(z) * (1 - sf) + G[i] * sf * (1 if o >= 0 else -1); Nn.append(z / np.linalg.norm(z)); uv.append((u0 + b * .5, s[i]))
        X = np.array(X); Nn = np.array(Nn); m.add(X, Nn, orient(X, grid_faces(k, 7), Nn), m.rigid(len(X), bone), part, np.array(uv), b=np.repeat(np.clip(far, 0, 1), 7), ao=np.repeat(np.clip(.45 + s * 1.6, 0, 1), 7))
    PR = PI([0, .2, .45, .7, .88, 1], [.70, .98, 1., .72, .34, .015])
    def fall(a0, a1, y1, wd, puff, u0, part, curl=0., n=8, flat=.30, tip=0.):      # 從帽內落下：髮根貼帽殼內側，中段蓬起，再收向臉
        e = float(edge(a0)); p = sph(np.array([a0]), np.array([e]))[0] * CR; rc = np.hypot(p[0], p[2] + cc[2] - ZC) - .014; y0 = cc[1] + p[1] + .001; C = []
        for t in np.linspace(0, 1, n):
            a = a0 + (a1 - a0) * t ** 1.4 + curl * np.sin(np.pi * t); y = y0 + (y1 - y0) * t; base = float(env(a, y)); k = np.clip(t / .55, 0, 1); k = k * k * (3 - 2 * k); C.append(at(a, y, np.float64((rc * (1 - k) + (base + .004) * k) + puff * np.sin(np.pi * t ** .9) ** 1. + tip * max(t - .7, 0) ** 1.5)))
        tuft(C, PR(np.linspace(0, 1, n)) * wd, part, u0, flat)
    # 瀏海甲：中間一束落在兩眼之間，兩側往外分；底層細束補空隙
    for i, (a0, a1, y1, wd, pf) in enumerate([(-.06, .05, 1.500, .032, .011), (.22, .17, 1.517, .030, .012), (-.30, -.24, 1.520, .034, .012), (.44, .56, 1.530, .040, .012), (-.54, -.68, 1.528, .040, .012), (.72, .96, 1.512, .038, .010), (-.80, -1.0, 1.508, .038, .010), (.10, .32, 1.534, .026, .006), (-.18, -.44, 1.535, .026, .006)]): fall(a0, a1, y1, wd, pf, i * 1.7, 13, curl=.04 * np.sign(a1))
    # 瀏海乙：旁分，整片往一側梳；丙：中分，兩片往外撥；丁：長短不齊、互相交錯，一束垂到眼旁
    for i, (a0, a1, y1, wd, pf) in enumerate([(.34, .16, 1.522, .036, .012), (.28, -.04, 1.508, .036, .013), (.14, -.32, 1.527, .042, .012), (-.14, -.66, 1.524, .044, .012), (.46, .62, 1.531, .038, .012), (.64, .92, 1.514, .040, .010), (-.50, -.96, 1.510, .040, .010), (.90, .98, 1.484, .034, .007), (-.90, -1.00, 1.484, .034, .007)]): fall(a0, a1, y1, wd, pf, 102 + i * 1.7, 13, curl=.03)
    for i, (a0, a1, y1, wd, pf) in enumerate([(.10, .46, 1.529, .036, .014), (.30, .72, 1.512, .040, .014), (.54, .96, 1.490, .040, .012), (.82, 1.04, 1.468, .034, .008)]):
        for q, s in enumerate((1, -1)): fall(a0 * s, a1 * s, y1 + .004 * q, wd, pf, 204 + (i * 2 + q) * 1.7, 13, curl=-.05 * s, tip=.05)
    fall(-.02, .13, 1.534, .015, .010, 204 + 8 * 1.7, 13, curl=.05)
    for i, (a0, a1, y1, wd, pf) in enumerate([(-.24, .04, 1.498, .032, .014), (.04, .27, 1.511, .032, .012), (.26, .50, 1.522, .034, .012), (-.40, -.27, 1.514, .030, .011), (-.58, -.70, 1.504, .036, .013), (.52, .76, 1.509, .036, .012), (.76, 1.02, 1.494, .036, .010), (-.82, -1.03, 1.488, .036, .010), (.16, -.10, 1.531, .020, .016), (-.10, -.46, 1.528, .024, .015)]): fall(a0, a1, y1, wd, pf, 306 + i * 1.7, 13, curl=.05 * np.sign(a1 - a0), tip=.04)
    # 側後髮三款：1 短髮（露出後頸，髮尾外翻）2 及肩、髮尾打薄 3 圓弧內彎的短鮑伯
    for s in (1, -1):
        fall(s * .98, s * .84, 1.412, .034, .013, 20.4 if s > 0 else 27.2, 22, curl=.10 * s, n=10, tip=.02); fall(s * 1.06, s * .96, 1.432, .034, .009, 23.8 if s > 0 else 30.6, 22, curl=.06 * s, n=9)      # 長鬢髮
        for i, (a0, a1, y1, wd, pf, tp) in enumerate([(1.00, .98, 1.470, .034, .008, .03), (1.32, 1.36, 1.473, .042, .010, .10), (1.62, 1.70, 1.468, .044, .012, .16), (1.94, 2.06, 1.462, .046, .012, .20)]): fall(s * a0, s * a1, y1, wd, pf, 102 + (i + (0 if s > 0 else 4)) * 1.7, 14, curl=.05 * s, tip=tp, n=7)
        for i, (a0, a1, y1, wd, pf) in enumerate([(1.00, .94, 1.448, .036, .010), (1.34, 1.26, 1.456, .040, .007), (1.68, 1.60, 1.444, .044, .008)]): fall(s * a0, s * a1, y1, wd, pf, 204 + (i + (0 if s > 0 else 3)) * 1.7, 14, curl=.04 * s)
        for i, (a0, a1, y1, wd, pf) in enumerate([(.98, .82, 1.436, .042, .015), (1.34, 1.24, 1.434, .050, .019), (1.70, 1.64, 1.428, .054, .021), (2.08, 2.04, 1.424, .056, .021)]): fall(s * a0, s * a1, y1, wd, pf, 306 + (i + (0 if s > 0 else 4)) * 1.7, 14, curl=-.03 * s, tip=-.16)
    for i in range(5): a = np.pi + (i - 2) * .36; fall(a, a + .05 * np.sin(i * 2.3), 1.443 + .008 * (i % 2), .050, .006, 102 + (8 + i) * 1.7, 14, tip=.06, n=7)
    for i in range(6): a = np.pi + (i - 2.5) * .40; fall(a, a + .06 * np.sin(i * 1.7), 1.482 + .010 * (i % 2), .044, .014, 102 + (13 + i) * 1.7, 14, tip=.24, n=7)
    for i in range(7): a = np.pi + (i - 3) * .36; fall(a, a + .05 * np.sin(i * 2.3), 1.412 + .018 * (i % 2), .058, .008, 204 + (6 + i) * 1.7, 14, tip=.10)
    for i in range(6): a = np.pi + (i - 2.5) * .36; fall(a, a, 1.452 + .012 * (i % 2), .050, .013, 204 + (13 + i) * 1.7, 14, tip=.14)
    for i in range(5): a = np.pi + (i - 2) * .38; fall(a, a, 1.424, .062, .021, 306 + (8 + i) * 1.7, 14, tip=-.16)
    # 馬尾：六束捲在一起，中段蓬、尾端散開
    ks = np.linspace(0, 1, 8); base = PI(ks, np.array([[0, 1.510, -.095], [0, 1.522, -.132], [0, 1.505, -.172], [0, 1.462, -.206], [0, 1.405, -.224], [0, 1.340, -.228], [0, 1.275, -.222], [0, 1.215, -.232]])); gg = PI(ks, np.array([.25, .60, .95, 1.05, 1., .95, .95, 1.1]) * .021); st = np.linspace(0, 1, 9)
    for i in range(6):
        th = i / 6 * 2 * np.pi + .3; c = np.array([np.cos(th), np.sin(th) * .35, np.sin(th) * .75]); C = base(st) + c * gg(st)[:, None]; C[:, 1] += .030 * (i % 3) * st ** 4; C[:, 0] += .010 * np.sin(st * 4.5 + i)
        tuft(C, PI(ks, np.array([.55, .95, 1.15, 1.15, 1., .82, .52, .02]) * .038)(st), 15, 59.5 + i * 1.7, .38, C.mean(0) - c * .2, soft=.3)
    for s in (1, -1):      # 緞帶
        tuft(np.array([[0, 1.518, -.112], [.030 * s, 1.540, -.120], [.058 * s, 1.545, -.124], [.066 * s, 1.522, -.126], [.036 * s, 1.508, -.122], [0, 1.514, -.114]]), np.array([.010, .024, .030, .028, .020, .010]), 18, .5, .2, (0, 1.5, 0)); tuft(np.array([[.004 * s, 1.514, -.116], [.028 * s, 1.480, -.142], [.040 * s, 1.440, -.150], [.046 * s, 1.418, -.164]]), np.array([.010, .018, .015, .002]), 18, .5, .15, (0, 1.5, 0))
    # 雙馬尾（第 2 款）：耳後兩束，往外再往下
    for s in (1, -1):
        P = PI(np.linspace(0, 1, 6), np.array([[.066 * s, 1.480, -.074], [.098 * s, 1.488, -.104], [.124 * s, 1.462, -.136], [.134 * s, 1.410, -.160], [.130 * s, 1.345, -.174], [.120 * s, 1.280, -.192]])); st = np.linspace(0, 1, 8)
        for i in range(4):
            th = i / 4 * 2 * np.pi + .4; c = np.array([np.cos(th), .3 * np.sin(th), np.sin(th)]); C = P(st) + c * (.016 * np.array([.2, .7, 1.05, 1.1, 1., .9, .9, 1.2]))[:, None]; C[:, 1] += .020 * (i % 3) * st ** 4; tuft(C, np.array([.45, .95, 1.2, 1.2, 1.05, .85, .5, .02]) * .034, 15, 102 + (i + (0 if s > 0 else 4)) * 1.7, .40, C.mean(0) - c * .2, soft=.3)
        for q in (1, -1): tuft(np.array([[.082 * s, 1.488, -.090], [.086 * s, 1.488 + .026 * q, -.092], [.094 * s, 1.488 + .040 * q, -.096], [.100 * s, 1.488 + .022 * q, -.100], [.090 * s, 1.488, -.096]]), np.array([.010, .024, .028, .022, .010]), 18, 102.5, .25, (0, 1.488, 0))
    # 辮子（第 3 款）：左右交疊的短束，尾端散開
    P = PI(np.linspace(0, 1, 6), np.array([[0, 1.476, -.100], [0, 1.468, -.130], [0, 1.425, -.158], [0, 1.365, -.174], [0, 1.300, -.182], [0, 1.235, -.196]]))
    for i in range(9):
        t0 = i * .088; q = 1 if i % 2 else -1; wd = .036 * (1 - .35 * t0) * (1. if i else .8); ts = np.linspace(t0, t0 + .20, 6); C = P(np.clip(ts, 0, 1)) + np.stack([q * wd * np.array([.10, .42, .52, .34, .02, -.22]), 0 * ts, -np.array([-.002, .006, .009, .007, .002, -.003])], 1); tuft(C, np.array([.35, .9, 1.1, 1., .7, .10]) * wd, 15, 204 + i * 1.7, .42, C.mean(0) + [0, 0, .06], soft=.3, root=P(0))
    for q in (-1, 0, 1): C = P(np.linspace(.84, 1, 5)) + np.outer(np.linspace(0, 1, 5), [.012 * q, -.022, -.004 * q]); tuft(C, np.array([.5, 1., 1., .6, .02]) * .024, 15, 204 + (10 + q) * 1.7, .45, C.mean(0) + [0, 0, .05], soft=.3, root=P(0))
    for q in (1, -1): tuft(np.array([P(.85), P(.85) + [.018 * q, .012, -.006], P(.85) + [.030 * q, .008, -.008], P(.85) + [.018 * q, -.008, -.006], P(.85)]), np.array([.008, .018, .022, .016, .008]), 18, 204.5, .3, P(.85) + [0, 0, .1], root=P(0))
    # 立領、領巾與胸針（跟著胸口動）
    th = np.linspace(.42, 2 * np.pi - .42, 21); rows = [(1.3685, .0545, 16), (1.384, .0455, 16), (1.406, .0430, 16)]
    X = np.array([[np.sin(t) * r * 1.02, y + .010 * np.cos(t) * -1, np.cos(t) * r * .98 - .004] for t in th for y, r, _ in rows]); n = np.array([[np.sin(t), .1, np.cos(t)] for t in th for _ in rows]); n /= np.linalg.norm(n, axis=1, keepdims=True); m.add(X, n, orient(X, grid_faces(21, 3), n), m.rigid(len(X), 'Chest'), 16, np.tile([[0, 0], [0, .5], [0, 1.]], (21, 1)))
    TORSO = [Loft((0, 1.15, 0), (0, 1.40, 0), [(0, 0, .085, .092, .096), (.24, 0, .088, .095, .104), (.42, 0, .089, .090, .108), (.58, 0, .085, .080, .106), (.70, 0, .076, .068, .092), (.80, 0, .064, .057, .070), (.88, 0, .051, .047, .05), (1., 0, .042, .040, .04)], 'Chest', .02)]
    ch = lambda x, y, off: drape(TORSO, np.array([[x, y, 0.]]), np.array([[0, 0, 1.]]), off, .3)[0]
    for x0, x1, y1, wd in ((-.005, -.017, 1.285, .030), (.005, .016, 1.272, .031), (0, .001, 1.318, .032)): tuft([ch(x0 + (x1 - x0) * t, 1.372 + (y1 - 1.372) * t, .006 + .012 * np.sin(np.pi * min(t + .25, 1))) for t in np.linspace(0, 1, 6)], np.array([.45, .75, 1., 1.05, 1., .75]) * wd, 19, .5, .22, (0, 1.3, -.1), 'Chest')
    la, lo = np.meshgrid(np.linspace(0, np.pi / 2, 4), np.linspace(0, 2 * np.pi, 11), indexing='ij'); la = la.ravel(); lo = lo.ravel(); d = np.stack([np.sin(la) * np.cos(lo), np.sin(la) * np.sin(lo), np.cos(la)], 1); X = ch(0, 1.360, .017) + d * [.0135, .0135, .008]; m.add(X, d, orient(X, grid_faces(4, 11), d), m.rigid(len(X), 'Chest'), 20, np.stack([np.sin(la) * np.cos(lo), np.sin(la) * np.sin(lo)], 1))
    # 鞭
    a = np.array([-.222, .84, .03]); b = np.array([-.222, .28, .03]); th = np.arange(4) * np.pi / 2; ring = np.stack([np.cos(th), 0 * th, np.sin(th)], 1)
    X = np.concatenate([a + ring * .008, b + ring * .006, b + [0, -.09, 0] + ring * [.004, 0, .016]]); n = np.tile(ring, (3, 1)); i = np.arange(12).reshape(3, 4)
    F2 = [t for r in range(2) for k in range(4) for t in ((i[r, k], i[r, (k + 1) % 4], i[r + 1, (k + 1) % 4]), (i[r, k], i[r + 1, (k + 1) % 4], i[r + 1, k]))]
    m.add(X, n, orient(X, F2, n), m.rigid(12, 'Whip'), 8); M = m.done()
    k = M['W'][:, [NAMES.index('Head')]]; c = np.array([0, 1.415, .01]); M['V'] = M['V'] + (M['V'] - c) * .16 * k - np.array([0, .020, 0]) * k; return M      # 頭略大，臉在手機上才看得清楚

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
        el, hh = two(sh, hn, .245, .232, pole); G['UpperArm.' + sd] = frame(el - sh, -pole); G['ForeArm.' + sd] = frame(hh - el, -pole); G['Hand.' + sd] = qm(ax(-.35 * one, 0), G['ForeArm.' + sd])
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
    fl = unseat(); print('unseat 最低頂點（不含鞭與馬尾）%.0f mm' % (skinned_low(fl, JOINTS, MESH, np.where((MESH['W'][:, NAMES.index('Whip')] < .5) & (np.abs(MESH['col'][:, 0] * 25.5 - 15) > .4) & (np.abs(MESH['col'][:, 0] * 25.5 - 18) > .4))[0]).min() * 1000))
    return {'ride_stumble': st, 'ride_jump': jp, 'ride_start': go, 'unseat_L': fl, 'unseat_R': mirror(fl, JOINTS), 'ride_cruise-loop': ride(g, (1.765, -.21), 1.36, (1.545, .74)), 'ride_push-loop': ride(g, (1.735, -.19), 1.42, (1.54, .82), 1.),
        'ride_whip-loop': ride(g, (1.74, -.19), 1.38, (1.54, .80), .7, whip=strike), 'ride_restrain-loop': ride(g, (1.76, -.32), .80, (1.60, .68), 0, .16),
        'ride_celebrate-loop': ride(g, (1.80, -.20), .42, (1.60, .52), 0, .04, whip=cheer),
        'ride_walk-loop': ride(wk, (1.66, -.06), .14, (1.57, .56), damp=.9, low=0), 'ride_trot-loop': ride(H.trot(), (1.68, -.08), .26, (1.60, .58), damp=.7, low=0, post=.11), 'ride_canter-loop': ride(H.canter(), (1.745, -.20), .92, (1.575, .64), damp=.55, low=.8), 'ride_tall-loop': ride(H.canter(), (1.715, -.12), .22, (1.575, .58), damp=.6, low=.25), 'ride_wave-loop': ride(idl, (1.66, -.06), .10, (1.57, .56), damp=1., low=0, whip=wave), 'ride_tip-loop': ride(idl, (1.66, -.06), .10, (1.57, .56), damp=1., low=0, whip=tip),
        'ride_idle-loop': ride(idl, (1.66, -.06), .10, (1.57, .56), damp=1., low=0)}
def hair_groups(M):
    """身體一個網格，每款瀏海、側後髮、髮束各一個，只畫選到的，手機不必處理看不見的頭髮。長鬢髮併入女用的款式"""
    p = (M['col'][:, 0] * 25.5 + .5).astype(int)[M['F'][:, 0]]; k = ((M['uv'][M['F'][:, 0], 0] + 5) // 102).astype(int); side = p == 22; hair = np.isin(p, (13, 14, 15, 18, 22))
    G = [('Body', ~hair)] + [('Bangs%d' % i, (p == 13) & (k == i)) for i in range(4)] + [('Back%d' % i, (p == 14) & (k == i) | side & (i > 1)) for i in (1, 2, 3)] + [('Tail%d' % i, np.isin(p, (15, 18)) & (k == i - 1) | side) for i in (1, 2, 3)]
    print('網格', {n: int(m.sum()) for n, m in G}); return G
if __name__ == '__main__':
    M = MESH = build(); print('騎師：頂點', len(M['V']), '三角面', len(M['F']), '骨骼', len(J)); write(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../horse/jockey.glb'), 'Jockey', JOINTS, M, clips(), hair_groups(M))
