"""最小 glTF 二進位輸出：骨骼靜止姿勢的旋轉皆為單位值，姿勢直接以模型軸向表示。"""
import json, struct, numpy as np
class Glb:
    def __init__(s): s.b = bytearray(); s.v = []; s.a = []
    def acc(s, x, ct, ty, target=None, mm=False, norm=False):
        while len(s.b) % 4: s.b += b'\0'
        raw = x.tobytes(); bv = dict(buffer=0, byteOffset=len(s.b), byteLength=len(raw))
        if target: bv['target'] = target
        s.v.append(bv); s.b += raw; a = dict(bufferView=len(s.v) - 1, componentType=ct, count=len(x), type=ty)
        if mm: a['min'] = np.atleast_1d(x.min(0)).tolist(); a['max'] = np.atleast_1d(x.max(0)).tolist()
        if norm: a['normalized'] = True
        s.a.append(a); return len(s.a) - 1
def f4(x): return np.ascontiguousarray(x, '<f4')
def _surface(g, mesh, idx):
    at = dict(POSITION=g.acc(f4(mesh['V']), 5126, 'VEC3', 34962, True), NORMAL=g.acc(f4(mesh['N']), 5126, 'VEC3', 34962),
        TEXCOORD_0=g.acc(f4(mesh['uv']), 5126, 'VEC2', 34962), TEXCOORD_1=g.acc(f4(mesh['uv2']), 5126, 'VEC2', 34962),
        COLOR_0=g.acc(np.ascontiguousarray(np.clip(mesh['col'] * 255 + .5, 0, 255).astype('u1')), 5121, 'VEC4', 34962, norm=True),
        JOINTS_0=g.acc(np.ascontiguousarray(mesh['J4'].astype('<u2')), 5123, 'VEC4', 34962), WEIGHTS_0=g.acc(f4(mesh['W4']), 5126, 'VEC4', 34962))
    return at, g.acc(np.ascontiguousarray(idx.astype('<u4')), 5125, 'SCALAR', 34963)
def write(path, name, joints, mesh, clips, groups=None):
    """joints: [(名稱, 父索引, 位置)]；clips: {名稱: (秒數, 四元數[F,J,4], 位移[F,J,3][, 只寫這些關節])}
    groups: [(網格名稱, 三角面遮罩)]，把同一副骨架上的模型拆成幾個可各自開關的網格"""
    g = Glb(); n = len(joints); pos = np.array([j[2] for j in joints], float)
    loc = np.array([pos[i] - (pos[j[1]] if j[1] >= 0 else 0) for i, j in enumerate(joints)])
    nodes = [dict(name=j[0], translation=loc[i].tolist()) for i, j in enumerate(joints)]
    for i, j in enumerate(joints):
        if j[1] >= 0: nodes[j[1]].setdefault('children', []).append(i)
    W = mesh['W']; top = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, top, 1); w[w < .02] = 0; w /= w.sum(1, keepdims=True)
    ib = np.tile(np.eye(4), (n, 1, 1)); ib[:, 3, :3] = -pos
    whole = dict(mesh, W4=w, J4=top); meshes = []
    for gn, mask in groups or [(name + 'Mesh', slice(None))]:
        F = mesh['F'][mask]; used, inv = np.unique(F, return_inverse=True); q = {k: v[used] for k, v in whole.items() if k not in ('F', 'W')}
        meshes.append((gn, *_surface(g, q, inv.reshape(-1))))
    nodes += [dict(name=m[0], mesh=i, skin=0) for i, m in enumerate(meshes)] + [dict(name=name, children=[0] + list(range(n, n + len(meshes))))]
    an = []
    for cn, c in clips.items():
        T, Q, P = c[:3]; keep = c[3] if len(c) > 3 else None
        F = len(Q); ti = g.acc(f4(np.linspace(0, T, F)), 5126, 'SCALAR', mm=True); ch = []; sa = []
        for j in range(n):
            if keep is not None and joints[j][0] not in keep: continue
            q = Q[:, j].copy()
            for i in range(1, F):
                if q[i] @ q[i - 1] < 0: q[i] *= -1
            sa.append(dict(input=ti, output=g.acc(f4(q), 5126, 'VEC4'))); ch.append(dict(sampler=len(sa) - 1, target=dict(node=j, path='rotation')))
            if np.abs(P[:, j] - loc[j]).max() > 1e-5:
                sa.append(dict(input=ti, output=g.acc(f4(P[:, j]), 5126, 'VEC3'))); ch.append(dict(sampler=len(sa) - 1, target=dict(node=j, path='translation')))
        an.append(dict(name=cn, samplers=sa, channels=ch))
    js = dict(asset=dict(version='2.0', generator='dream-keiba art/tools'), scene=0, scenes=[dict(nodes=[len(nodes) - 1])], nodes=nodes,
        meshes=[dict(name=m[0] if groups else name, primitives=[dict(attributes=m[1], indices=m[2], material=0)]) for m in meshes], materials=[dict(name=name)],
        skins=[dict(joints=list(range(n)), skeleton=0, inverseBindMatrices=g.acc(f4(ib.reshape(n, 16)), 5126, 'MAT4'))], animations=an)
    if not an: js.pop('animations')
    js.update(accessors=g.a, bufferViews=g.v, buffers=[dict(byteLength=len(g.b))])
    j = json.dumps(js, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); b = bytes(g.b) + b'\0' * (-len(g.b) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(b)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(b), b'BIN\0') + b)
