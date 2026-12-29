"""量測臉部起伏，輸出 face_relief.npz（t, u, Z）。只在要重新量測時執行：python3 face_relief.py 女.vrm 男.vrm
來源為 VRoid Project 以 CC0 釋出的 Base_Female、Base_Male：https://opengameart.org/content/vroid-studio-cc0-models
t 為高度（下巴 0、眼睛 1），u 為左右（該高度的臉緣為 1），Z 為相對兩眼之間的深度，單位為眼睛高度的臉半寬。"""
import json, os, struct, sys
import numpy as np
from scipy.ndimage import gaussian_filter
U = np.linspace(-1, 1, 81); T = np.linspace(0, 2.15, 130)
def load(p):
    b = open(p, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); B = b[28 + n:]; assert j['extensions']['VRM']['meta']['licenseName'] == 'CC0'
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; c = {'SCALAR': 1, 'VEC3': 3}[a['type']]; return np.frombuffer(B, {5126: '<f4', 5125: '<u4', 5123: '<u2'}[a['componentType']], a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)
    out = []
    for m in j['meshes']:
        for q in m['primitives'] if m['name'].startswith('Face') else []:
            n = j['materials'][q['material']]['name']; I = acc(q['indices']).ravel().astype(int); V = acc(q['attributes']['POSITION']) * [-1., 1, -1]
            if any(k in n for k in ('Face_00_SKIN', 'EyeWhite', 'EyeIris')) and np.abs(V[I, 0]).max() < .1: out.append(V[I].reshape(-1, 3, 3))      # 不含耳朵
    return np.concatenate(out)
def depth(tri, x, y):
    Z = np.full((len(y), len(x)), np.nan)
    for a, b, c in tri:
        d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-12: continue
        P = np.array([a, b, c]); i = slice(*np.searchsorted(x, [P[:, 0].min(), P[:, 0].max() + 1e-9])); k = slice(*np.searchsorted(y, [P[:, 1].min(), P[:, 1].max() + 1e-9])); X, Y = np.meshgrid(x[i], y[k])
        if X.size == 0: continue
        u = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d; v = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d; z = a[2] + u * (b[2] - a[2]) + v * (c[2] - a[2]); s = Z[k, i]; s[:] = np.where((u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6), np.fmax(s, z), s)
    return Z
def measure(tri, eye):
    chin = tri[..., 1].min(); x = np.linspace(-.1, .1, 401); y = chin + .0006 + (eye - chin) * T; D = depth(tri, x, y); hw = np.array([x[~np.isnan(q)].max() for q in D]); W = np.interp(1, T, hw)
    Z = np.array([np.interp(U * h * .985, x[~np.isnan(q)], q[~np.isnan(q)]) for q, h in zip(D, hw)]); Z = (Z + Z[:, ::-1]) / 2; return (Z - np.interp(1, T, Z[:, 40])) / W, hw / W
if __name__ == '__main__':
    (a, wa), (b, wb) = measure(load(sys.argv[1]), 1.4455), measure(load(sys.argv[2]), 1.602); Z = gaussian_filter((a + b) / 2, (.7, .7), mode='nearest'); np.savez_compressed(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'face_relief.npz'), t=T, u=U, Z=Z.astype('f4'))
    for h in (0, .1, .25, .385, .5, .645, .8, 1, 1.3, 1.7, 2.1): i = np.argmin(abs(T - h)); print(h, '寬 %.2f' % ((wa + wb)[i] / 2), 'Z', Z[i, [40, 46, 52, 58, 64, 70, 76, 80]].round(2))
