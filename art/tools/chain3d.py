"""3D 關節鏈解算：參考姿勢 + 地面不可穿透 + 可選的固定落點，整段一次求解。角度皆為局部角。"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
from scipy.spatial.transform import Rotation as Rot
FPS = 30
def times(T): return np.arange(int(round(T * FPS)) + 1) / FPS
def track(t, *kp):
    k = np.array(kp, float); return np.full(len(t), k[0, 1]) if len(k) == 1 else PchipInterpolator(k[:, 0], k[:, 1])(np.clip(t, k[0, 0], k[-1, 0]))
def tracks(t, keys):
    """keys: [(時間, [各變數])] → (F, n)"""
    return np.stack([track(t, *[(a, v[i]) for a, v in keys]) for i in range(len(keys[0][1]))], 1)
def R(ax, a):
    c, s = np.cos(a), np.sin(a); M = np.zeros((len(a), 3, 3)); i = 'xyz'.index(ax); j, k = (i + 1) % 3, (i + 2) % 3
    M[:, i, i] = 1; M[:, j, j] = c; M[:, k, k] = c; M[:, j, k] = -s; M[:, k, j] = s; return M
def ap(M, v): return np.einsum('fij,j->fi', M, np.asarray(v, float)) if np.ndim(v) == 1 else np.einsum('fij,fj->fi', M, v)

class Chain:
    """joints: [(名稱, 相對父關節位移, 軸字串)]；points: [(關節, 位移, 半徑)]；end: (關節, 位移)"""
    def __init__(s, joints, points, end): s.j = joints; s.p = points; s.e = end; s.nv = sum(len(j[2]) for j in joints)
    def fk(s, Rb, pb, X):
        M, p, v, out = Rb, pb, 0, []
        for _, off, axes in s.j:
            p = p + ap(M, off)
            for a in axes: M = M @ R(a, X[:, v]); v += 1
            out.append((M, p))
        return out
    def solve(s, Rb, pb, ref, target=None, wt=None, first=None, last=None, wref=.8, wsm=2.5, flat=None):
        F, n = len(ref), s.nv; wt = np.zeros(F) if wt is None else wt; target = np.zeros((F, 3)) if target is None else target
        flat = np.zeros(F) if flat is None else flat
        fix = [(f, x) for f, x in ((0, first), (F - 1, last)) if x is not None]
        def res(x):
            X = x.reshape(F, n); fk = s.fk(Rb, pb, X); o = [wref * (X - ref)]
            for j, off, r in s.p: o.append(25 * np.maximum(r - (fk[j][1] + ap(fk[j][0], off))[:, 1:2], 0))
            M, p = fk[s.e[0]]; o.append(wt[:, None] * (p + ap(M, s.e[1]) - target)); o.append((flat * M[:, 1, 2])[:, None])  # 蹄底保持水平
            d = np.zeros((F, n)); d[1:-1] = wsm * (X[:-2] + X[2:] - 2 * X[1:-1])
            k = np.zeros((F, n))
            for f, v in fix: k[f] = 60 * (X[f] - v)
            return np.concatenate(o + [d, k], 1).ravel()
        x0 = ref.copy()
        for f, v in fix: x0[f] = v
        w = len(res(x0.ravel())) // F; Sp = lil_matrix((w * F, n * F), dtype=int)
        for f in range(F): Sp[f * w:(f + 1) * w, max(0, f - 1) * n:min(F, f + 2) * n] = 1
        return least_squares(res, x0.ravel(), jac_sparsity=Sp, max_nfev=60).x.reshape(F, n)
    def local(s, X):
        """→ {名稱: 局部旋轉矩陣}"""
        v, o = 0, {}
        for n, _, axes in s.j:
            M = np.tile(np.eye(3), (len(X), 1, 1))
            for a in axes: M = M @ R(a, X[:, v]); v += 1
            o[n] = M
        return o

def pack(t, joints, L, root, pos):
    """局部旋轉 → glb 片段。root: 位移由 pos 給定的骨"""
    names = [j[0] for j in joints]; F = len(t); Q = np.zeros((F, len(joints), 4)); Q[..., 3] = 1
    T = np.tile(np.array([np.array(q, float) - (np.array(joints[p][2]) if p >= 0 else 0) for _, p, q in joints]), (F, 1, 1))
    for n, M in L.items(): Q[:, names.index(n)] = Rot.from_matrix(M).as_quat()
    T[:, names.index(root)] = pos; return t[-1], Q, T
def mirror(clip, joints):
    T, Q, P = clip; names = [j[0] for j in joints]; sw = [names.index(n[:-2] + ('.R' if n.endswith('.L') else '.L')) if n[-2:] in ('.L', '.R') and n[:-2] + ('.R' if n.endswith('.L') else '.L') in names else i for i, n in enumerate(names)]
    return T, Q[:, sw] * [1, -1, -1, 1], P[:, sw] * [-1, 1, 1]
def skinned_low(clip, joints, mesh, sel=None):
    """每一格最低頂點高度，驗證有沒有穿地"""
    T, Q, P = clip; V = mesh['V']; W = mesh['W']
    if sel is not None: V = V[sel]; W = W[sel]
    pos = np.array([j[2] for j in joints], float); out = []
    for f in range(len(Q)):
        M = []; o = np.zeros(len(V))
        for i, (_, p, _) in enumerate(joints):
            r = Rot.from_quat(Q[f, i]).as_matrix(); M.append((r, P[f, i]) if p < 0 else (M[p][0] @ r, M[p][0] @ P[f, i] + M[p][1])); o += W[:, i] * ((V - pos[i]) @ M[i][0][1] + M[i][1][1])
        out.append(o.min())
    return np.array(out)
