"""以截面放樣 (loft) + 平滑聯集建立有機網格。座標：Y 上、+Z 前、+X 為馬的左側。"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from skimage.measure import marching_cubes

class Loft:
    """沿 a→b 的直線放樣。rows: (t, 中心偏移, 法線側高, 反側高, 半寬)"""
    def __init__(s, a, b, rows, bones, k=.04, xoff=0., p=2.):
        s.a = np.array(a, float); s.b = np.array(b, float); s.L = np.linalg.norm(s.b - s.a)
        s.d = (s.b - s.a) / s.L; n = np.array([0, s.d[2], -s.d[1]]); s.n = n / np.linalg.norm(n)
        s.u = np.cross(s.n, s.d); r = np.array(rows, float); s.t0, s.t1 = r[0, 0], r[-1, 0]
        s.f = PchipInterpolator(r[:, 0], r[:, 1:]); s.k = k; s.p = p
        s.bones = bones if isinstance(bones, list) else [(0., bones)]
    def coords(s, P):
        q = P - s.a; return q @ s.d / s.L, q @ s.n, q @ s.u
    def dist(s, P):
        t, m, x = s.coords(P); tc = np.clip(t, s.t0, s.t1); o, up, dn, w = s.f(tc).T
        m = m - o; h = np.where(m > 0, up, dn)
        r = (np.abs(x / w) ** s.p + np.abs(m / h) ** s.p) ** (1 / s.p)
        q = np.hypot(x, m); rad = np.where(r > .05, (r - 1) * q / np.maximum(r, 1e-6), -np.minimum(w, h))
        e = np.abs(t - tc) * s.L
        return np.where(e > 0, np.hypot(np.maximum(rad, 0), e), rad)
    def weights(s, P, names):
        """依軸向位置在骨骼間線性過渡"""
        t = s.coords(P)[0]; W = np.zeros((len(P), len(names))); ts = [b[0] for b in s.bones]
        for i, (_, b) in enumerate(s.bones):
            e = np.zeros(len(ts)); e[i] = 1; W[:, names.index(b)] += np.interp(t, ts, e)
        return W

def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4

def field(prims, P):
    d = prims[0].dist(P)
    for q in prims[1:]: d = smin(d, q.dist(P), q.k)
    return d

def grad(prims, P, e=.004):
    G = np.stack([field(prims, P + np.eye(3)[i] * e) - field(prims, P - np.eye(3)[i] * e) for i in range(3)], 1)
    return G / np.maximum(np.linalg.norm(G, axis=1, keepdims=True), 1e-9)

def polygonize(prims, lo, hi, step, tris, keep=None):
    """只算 x>=0 半邊，減面後鏡射，保證左右對稱。keep(V) 0 到 1：越大越保留細節。"""
    import bpy
    ax = [np.arange(l, h + step, step) for l, h in zip(lo, hi)]
    G = np.stack(np.meshgrid(*ax, indexing='ij'), -1); D = field(prims, G.reshape(-1, 3)).reshape(G.shape[:3])
    V, F, _, _ = marching_cubes(D, 0, spacing=(step,) * 3); V += [a[0] for a in ax]; F = F[:, ::-1]
    me = bpy.data.meshes.new('t'); me.from_pydata(V.tolist(), [], F.tolist()); ob = bpy.data.objects.new('t', me)
    bpy.context.scene.collection.objects.link(ob); m = ob.modifiers.new('d', 'DECIMATE'); m.ratio = tris / 2 / len(F)
    if keep is not None:
        g = ob.vertex_groups.new(name='k'); w = np.round(keep(V) * 8) / 8
        for q in np.unique(w): g.add(np.where(w == q)[0].tolist(), float(q), 'REPLACE')
        m.vertex_group = 'k'; m.invert_vertex_group = True; m.vertex_group_factor = 1.
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); ev.calc_loop_triangles()
    V = np.array([v.co[:] for v in ev.vertices]); F = np.array([t.vertices[:] for t in ev.loop_triangles])
    E = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1)
    u, c = np.unique(E, axis=0, return_counts=True); bd = np.unique(u[c == 1])
    seam = np.zeros(len(V), bool); seam[bd] = True
    for _ in range(3):
        g = grad(prims, V); V = V - g * field(prims, V)[:, None]; V[seam, 0] = 0
    n = len(V); mp = np.where(seam, np.arange(n), 0); other = np.where(~seam)[0]; mp[other] = n + np.arange(len(other))
    V2 = np.concatenate([V, V[other] * [-1, 1, 1]]); F2 = np.concatenate([F, mp[F][:, ::-1]])
    N = grad(prims, V2); fn = np.cross(V2[F2[:, 1]] - V2[F2[:, 0]], V2[F2[:, 2]] - V2[F2[:, 0]])
    if (fn * N[F2[:, 0]]).sum() < 0: F2 = F2[:, ::-1]
    return V2, N, F2

def ao(prims, V, N):
    """由距離場近似環境遮蔽"""
    o = np.zeros(len(V))
    for d, w in ((.03, .5), (.08, .3), (.18, .2)): o += w * np.clip(field(prims, V + N * d) / d, 0, 1)
    return o

def skin(prims, V, names, soft=.022):
    D = np.stack([q.dist(V) for q in prims], 1); A = np.exp(-(D - D.min(1, keepdims=True)) / soft)
    W = sum(A[:, [i]] * q.weights(V, names) for i, q in enumerate(prims)); return W / W.sum(1, keepdims=True)
