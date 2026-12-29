"""步態解算。先決定蹄的軌跡（著地時嚴格以「步幅 × 相位」後退），再對整個週期一次解出關節角度。
角度 a 為繞 +X 的絕對角：正值 = 前端朝下／腿往後擺。相位 0 = 後側後腿（非領先側）著地。"""
import numpy as np
from scipy.optimize import least_squares
from scipy.interpolate import CubicHermiteSpline, CubicSpline
from horse_model import J, JOINTS, NAMES, POS, FORE, HIND, SOLE_F, SOLE_H
N = 60; SEC = 2.0; PH = np.arange(N) / N; TAU = 2 * np.pi
SPINE = ['Root', 'Body', 'Loin', 'Pelvis', 'Chest', 'Neck1', 'Neck2', 'Neck3', 'Head', 'Ear.L', 'Ear.R', 'Tail1', 'Tail2', 'Tail3', 'Tail4']
def cycles(k):
    """之後的步態以 k 個週期為一段"""
    global N, SEC, PH; N = 60 * k; SEC = 2.0 * k; PH = np.arange(N) / 60
def rx(v, a): c, s = np.cos(a), np.sin(a); return np.stack([v[..., 0] * c - v[..., 1] * s, v[..., 0] * s + v[..., 1] * c], -1)  # (y, z)
def wave(p, amp, peak): return amp * np.cos(TAU * (p - peak))

class Gait:
    """a: 各脊椎骨的絕對角 (N,)；by/bz: Body 位移；feet: {(F|H, 0 後側腿 | 1 領先側腿): (z(p), y(p), 蹄角(p), 著地遮罩)}"""
    def __init__(s): s.a = {n: np.zeros(N) for n in SPINE}; s.by = np.zeros(N); s.bz = np.zeros(N); s.legs = {}; s.meta = {}; s.pin = False; s.warp = None; s.side = 0.
    def spine(s):
        """回傳每個脊椎骨的世界位置 (y,z)"""
        P = {'Root': np.zeros((N, 2))}
        for n, par, q in J:
            if n in SPINE and par:
                P[n] = P[par] + rx(np.tile((POS[n] - POS[par])[1:], (N, 1)), s.a[par])
                if n == 'Body': P[n] = P[n] + np.stack([s.by, s.bz], 1)
        return P

def foot_path(td, duty, stride, z_td, swing, off):
    """swing: [(s, z, y, 蹄角)]，s 為騰空期內的相對時間。"""
    z_lo = z_td - stride * duty; T = 1 - duty; sw = np.array(swing, float)
    t = np.r_[0, sw[:, 0], 1] * T
    fz = CubicSpline(t, np.r_[z_lo, sw[:, 1], z_td], bc_type=((1, -stride * .9), (1, -stride * .75)))
    fy = CubicSpline(t, np.r_[0, sw[:, 2], 0], bc_type=((1, .8), (1, -1.1))); fh = CubicSpline(t, np.r_[off, sw[:, 3], 0], bc_type='natural')
    u = (PH - td) % 1.0; st = u < duty - 1e-9
    z = np.where(st, z_td - stride * u, fz(np.clip(u - duty, 0, T))); y = np.where(st, 0, np.maximum(fy(np.clip(u - duty, 0, T)), 0))
    h = np.where(st, 0, fh(np.clip(u - duty, 0, T))); return z, y, h, st, u

def multi_path(tds, duty, z_td, swings, off, dist, first=None):
    """多個不等距著地。tds/duty/z_td 逐次給定；dist(p)：根節點已前進的距離。swings[i] = 第 i 次著地之前的擺動。
    first=(z, 離地時刻)：一開始就站著。回傳同 foot_path，另把 u 對應到 0..1 以套用參考曲線。"""
    z = np.zeros(N); y = np.zeros(N); h = np.zeros(N); st = np.zeros(N, bool); u = np.zeros(N); p = PH; v = lambda t: (dist(t + 1e-3) - dist(t - 1e-3)) / 2e-3
    lift = [(first[1], first[0] - dist(first[1]) + dist(0))] if first else []; segs = [(0., first[1], first[0], 0.)] if first else []
    segs += [(t, t + d, zt, t) for t, d, zt in zip(tds, duty, z_td)]
    for a, b, zt, t0 in segs:
        m = (p >= a - 1e-9) & (p < b - 1e-9); z[m] = zt - (dist(p[m]) - dist(a)); st[m] = True; u[m] = (p[m] - a) / (b - a) * DU
    for i in range(len(segs) - 1):
        a, b = segs[i][1], segs[i + 1][0]; zb = segs[i][2] - (dist(a) - dist(segs[i][0])); zf = segs[i + 1][2]; T = b - a; sw = np.array(swings[i], float); t = np.r_[0, sw[:, 0], 1] * T
        za = zb + (zf - zb) * sw[:, 1] + sw[:, 2]; k = min(T / .82, 1.)
        fz = CubicSpline(t, np.r_[zb, za, zf], bc_type=((1, -v(a) * .85), (1, -v(b) * .75))); fy = CubicSpline(t, np.r_[0, sw[:, 3], 0], bc_type=((1, .8 * k), (1, -1.1 * k))); fh = CubicSpline(t, np.r_[off, sw[:, 4], 0], bc_type='natural')
        m = (p >= a - 1e-9) & (p < b - 1e-9); x = p[m] - a; z[m] = fz(x); y[m] = np.maximum(fy(x), 0); h[m] = fh(x); u[m] = DU + (1 - DU) * x / T
    return z, y, h, st, u
DU = .18
def solve_leg(chain, sole, base, base_a, path, ref, lim, par, pin=False):
    """整個週期的平面 IK。base: 第一個關節的世界位置"""
    z, y, h, st, u = path; n = len(chain); off = [np.array(chain[i + 1][1][1:]) - np.array(chain[i][1][1:]) for i in range(n - 1)] + [np.array(sole[1:]) - np.array(chain[-1][1][1:])]
    tgt = np.stack([y, z], 1); R = np.array([[f(v) for v in u] for f in ref]).T  # 參考絕對角 (N, n)
    wt = np.where(st, 60., 14.)[:, None]; near = st | (u > .97); sm = np.full((N, 1), 2.2); hold = np.zeros((N, 1)); rw = np.full((N, 1), .55)
    if pin: sm[[0, -1]] = 0; hold[0] = 60; rw[PH < .25] = .15  # 不循環的片段：第一格固定為站姿
    def fk(A):
        p = base.copy()
        for i in range(n): p = p + rx(np.tile(off[i], (N, 1)), A[:, i])
        return p
    def res(x):
        A = x.reshape(N, n); o = [(wt * (fk(A) - tgt)).ravel(), (np.where(near, 12., 1.)[:, None] * (A[:, -1:] - h[:, None])).ravel(), np.hypot(rw, hold).repeat(n, 1).ravel() * (A - np.where(hold > 0, 0, R)).ravel()]
        o.append((sm * (np.roll(A, 1, 0) + np.roll(A, -1, 0) - 2 * A)).ravel())
        rel = np.diff(np.concatenate([base_a[:, None], A], 1), axis=1)
        for i, (lo, hi) in enumerate(lim): o.append(8 * np.maximum(lo - rel[:, i], 0) + 8 * np.maximum(rel[:, i] - hi, 0))
        if par: o.append(1.2 * (rel[:, 1] + rel[:, 2] - .15))  # 後腿膝、飛節連動
        return np.concatenate(o)
    from scipy.sparse import lil_matrix
    m = len(res(R.ravel())); Sp = lil_matrix((m, N * n), dtype=int); rows = [2 * n // n * 1]
    r = 0
    for f in range(N): Sp[2 * f:2 * f + 2, f * n:f * n + n] = 1
    r = 2 * N
    for f in range(N): Sp[r + f, f * n + n - 1] = 1
    r += N
    for k in range(N * n): Sp[r + k, k] = 1
    r += N * n
    for f in range(N):
        for i in range(n):
            for g in (-1, 0, 1): Sp[r + f * n + i, ((f + g) % N) * n + i] = 1
    r += N * n
    for i in range(n):
        for f in range(N): Sp[r + f, f * n:f * n + n] = 1
        r += N
    if par:
        for f in range(N): Sp[r + f, f * n:f * n + n] = 1
    A = least_squares(res, R.ravel(), jac_sparsity=Sp, max_nfev=80).x.reshape(N, n)
    e = np.linalg.norm(fk(A) - tgt, axis=1); return A, e[st].max(), e[~st].max(initial=0)

def curve(*kp):
    """週期性參考曲線；u = 自著地起算的相位"""
    k = np.array(kp, float); f = CubicSpline(np.r_[k[:, 0], k[0, 0] + 1], np.r_[k[:, 1], k[0, 1]], bc_type='periodic'); return lambda u: float(f(u))
LIM_F = [(-.55, .6), (-.5, .9), (-1.7, .35), (-.02, 2.3), (-.85, 1.3), (-.8, 1.0)]
LIM_H = [(-1.0, .75), (-.55, 1.2), (-1.35, .5), (-.85, 1.4), (-.8, 1.0)]

def bake(g, mirror=False):
    P = g.spine(); abs_a = {n: g.a[n] for n in SPINE}; rep = []; spread = {}
    for (kind, lead), (path, ref) in g.legs.items():
        ch, sole, lim, par = (FORE, SOLE_F, LIM_F, 'Chest') if kind == 'F' else (HIND, SOLE_H, LIM_H, 'Pelvis')
        base = P[par] + rx(np.tile((np.array(ch[0][1]) - POS[par])[1:], (N, 1)), g.a[par])
        A, e, e2 = solve_leg(ch, sole, base, g.a[par], path, ref, lim, kind == 'H', g.pin); rep.append((kind + str(lead), round(e * 1000, 1), round(e2 * 1000)))
        sd = '.R' if (lead == 1) == mirror else '.L'  # 預設左領先
        if g.side:   # 側步：腿繞關節往旁邊擺，擺角由蹄的前後位置決定；腿平面傾斜後高度要補回來
            k = 1 if kind == 'F' else 0; off = np.array(ch[1][1][1:]) - np.array(ch[0][1][1:])
            for _ in range(3):
                py = base[:, 0] + (rx(np.tile(off, (N, 1)), A[:, 0])[:, 0] if k else 0); z, y, h, st, u = path; dx = -np.tan(g.side) * (z - (z[st].max() + z[st].min()) / 2); hy = py - y; phi = np.arctan2(dx, hy)
                A, e, e2 = solve_leg(ch, sole, base, g.a[par], (z, py - hy / np.cos(phi), h, st, u), ref, lim, kind == 'H', g.pin)
            rep[-1] = (kind + str(lead), round(e * 1000, 1), round(e2 * 1000)); spread[ch[k][0] + sd] = phi
        for i, (n, _) in enumerate(ch): abs_a[n + sd] = A[:, i]
    Q = np.zeros((N + 1, len(J), 4)); T = np.zeros((N + 1, len(J), 3))
    for i, (n, pi, q) in enumerate(JOINTS):
        r = abs_a[n] - (abs_a[NAMES[pi]] if pi >= 0 else 0); r = np.r_[r, r[0]]; Q[:, i, 0] = np.sin(r / 2); Q[:, i, 3] = np.cos(r / 2)
        T[:, i] = np.array(q, float) - (np.array(JOINTS[pi][2]) if pi >= 0 else 0)
    for n, f in spread.items():   # 先繞 X 再繞 Z（父骨座標）
        i = NAMES.index(n); f = np.r_[f, f[0]] / 2; x, w = Q[:, i, 0].copy(), Q[:, i, 3].copy(); Q[:, i] = np.stack([np.cos(f) * x, np.sin(f) * x, np.sin(f) * w, np.cos(f) * w], 1)
    b = NAMES.index('Body'); T[:, b, 1] += np.r_[g.by, g.by[0]]; T[:, b, 2] += np.r_[g.bz, g.bz[0]]
    return (SEC, Q, T), rep

def tail(g, base, amp, pk, spread=.35):
    for i, n in enumerate(('Tail1', 'Tail2', 'Tail3', 'Tail4')): g.a[n] = base * (1 - i * .08) + wave(PH, amp * (1 + i * .35), pk + i * .09)

def ident(p): return p
def gallop_body(k, drop=0., nod=1., peak=.50, neck=0., head=0., croup=0., tail_=.72):
    g = Gait(); p = PH; a = g.a; nk = nod
    g.by = -.035 - drop + wave(p, .040, .86); pit = -wave(p, .045, .17); a['Body'] = pit
    a['Loin'] = pit - wave(p, .07 * k, .95); a['Pelvis'] = pit - wave(p, .17 * k, .95) - .03 + croup; a['Chest'] = pit + wave(p, .02, .95)
    nod = wave(p, .075 * nk, peak); a['Neck1'] = .36 + neck + nod; a['Neck2'] = .33 + neck + nod * 1.1; a['Neck3'] = .24 + neck * .8 + nod; a['Head'] = -.20 + head + nod * .55
    a['Ear.L'] = a['Ear.R'] = a['Head'] - .55; tail(g, tail_, .10, .3); return g
def gallop(stride, df, dh, k=1., lift=1., hind=None, **body):
    g = gallop_body(k, **body); hind = lift if hind is None else hind; td = {('H', 0): 0., ('H', 1): .12, ('F', 0): .33, ('F', 1): .505}
    for (kd, ld), t in td.items():
        if kd == 'F':
            zc = .36; x = stride * df; z_td = zc + .53 * x + (.03 if ld else -.02); zb = z_td - x
            sw = [(.12, zb - .13, .24, 1.35), (.34, zb + .20, .54 * lift, 2.15), (.56, zc + .30, .56 * lift, 1.55), (.78, z_td + .10, .38 * lift, .15), (.93, z_td + .13, .10, -.22)]
            ref = [curve((0, -.12), (df, .12), (.45, .12), (.7, -.2)), curve((0, -.35), (df, .35), (.4, .1), (.7, -.55)), curve((0, -.45), (df, .5), (.4, .1), (.62, -.85), (.85, -.75)),
                curve((0, -.45), (df, .5), (.42, 1.75), (.62, .9), (.85, -.4)), curve((0, -.65), (df * .5, -.55), (df, .5), (.42, 2.3), (.65, 1.4), (.87, -.4)), curve((0, 0), (df, .3), (.42, 2.3), (.65, 1.5), (.87, -.2))]
            g.legs[kd, ld] = foot_path(t, df, stride, z_td, sw, .75), ref; g.meta[kd, ld] = (t, df, z_td, [(s, (z - zb) / (z_td - zb), 0, y, h) for s, z, y, h in sw], .75)
        else:
            zc = -.53; x = stride * dh; z_td = zc + .50 * x + (.05 if ld else 0); zb = z_td - x
            sw = [(.12, zb - .16, .22, 1.35), (.34, zb + .12, .50 * hind, 1.75), (.58, zc + .22, .44 * hind, .95), (.80, z_td + .08, .25, .05), (.94, z_td + .12, .07, -.18)]
            ref = [curve((0, -.45), (dh, .45), (.4, .15), (.7, -.5)), curve((0, -.35), (dh, .3), (.42, .7), (.7, .1)), curve((0, -.45), (dh, .45), (.42, .1), (.7, -.7)),
                curve((0, -.6), (dh, .5), (.42, 1.0), (.7, 0)), curve((0, 0), (dh, .5), (.42, 1.5), (.7, .4))]
            g.legs[kd, ld] = foot_path(t, dh, stride, z_td, sw, .8), ref; g.meta[kd, ld] = (t, dh, z_td, [(s, (z - zb) / (z_td - zb), 0, y, h) for s, z, y, h in sw], .8)
    return g
def walk_proud(stride=1.75):
    """昂首步行：頸部拱起、下巴收、抬膝高，著地時序與一般步行相同，可以直接混合"""
    g = walk(stride, 1.75); p = PH; a = g.a; g.by = -.010 + .016 * np.cos(2 * TAU * (p - .1)); nod = .035 * np.cos(2 * TAU * (p - .30))
    for n, v in (('Neck1', -.34), ('Neck2', -.16), ('Neck3', .10), ('Head', .30)): a[n] = v + nod
    a['Ear.L'] = a['Ear.R'] = a['Head'] + .25; tail(g, .42, .06, .2); return g
SIDE = .36   # 側步時馬身與前進方向的夾角（弧度），同 horse_visual.gd
def walk_side(s):
    """側步：馬身斜著走，腿交叉往旁邊踏。s = +1 馬頭偏左"""
    g = walk(1.75 * np.cos(SIDE), 1.2); a = g.a; g.side = SIDE * s
    for n, v in (('Neck1', -.14), ('Neck2', -.06), ('Neck3', .04), ('Head', .16)): a[n] = a[n] + v
    tail(g, .12, .05, .2); return g
def one_shot(sec, n, f):
    """只播一次的疊加動作。f(u) -> {骨骼: (x, y, z)}，首尾都是 0"""
    u = np.linspace(0, 1, n + 1); d = f(u); Q0, T0 = rest(); Q = np.repeat(Q0[:1], n + 1, 0); T = np.repeat(T0[:1], n + 1, 0); mul = lambda a, b: np.stack([a[:, 3] * b[:, 0] + a[:, 0] * b[:, 3] + a[:, 1] * b[:, 2] - a[:, 2] * b[:, 1], a[:, 3] * b[:, 1] - a[:, 0] * b[:, 2] + a[:, 1] * b[:, 3] + a[:, 2] * b[:, 0], a[:, 3] * b[:, 2] + a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0] + a[:, 2] * b[:, 3], a[:, 3] * b[:, 3] - a[:, 0] * b[:, 0] - a[:, 1] * b[:, 1] - a[:, 2] * b[:, 2]], 1)
    def q(ax, r): o = np.zeros((n + 1, 4)); o[:, ax] = np.sin(r / 2); o[:, 3] = np.cos(r / 2); return o
    for k, (x, y, z) in d.items(): Q[:, NAMES.index(k)] = mul(mul(q(1, y + 0 * u), q(2, z + 0 * u)), q(0, x + 0 * u))
    return sec, Q, T, list(d)
def key(*kp): k = np.array(kp, float); f = CubicSpline(k[:, 0], k[:, 1], bc_type='clamped'); return f
def toss(u):
    """甩頭：先低一下，猛然抬起再甩兩次，尾巴跟著掃"""
    n = key((0, 0), (.14, .12), (.30, -.25), (.46, .10), (.60, -.17), (.76, .05), (1, 0))(u); h = key((0, 0), (.18, -.10), (.34, .30), (.50, -.14), (.64, .22), (.80, -.04), (1, 0))(u); e = np.sin(np.pi * u) ** 2; r = e * np.sin(TAU * 3.0 * u); w = e * np.sin(TAU * 1.5 * u)
    return {'Neck1': (n, .06 * w, 0), 'Neck2': (n * .7, .08 * w, .05 * r), 'Neck3': (n * .4, .06 * w, .10 * r), 'Head': (h, 0, .24 * r), 'Ear.L': (-.5 * e, 0, 0), 'Ear.R': (-.5 * e, 0, 0), 'Tail1': (.10 * e, 0, .30 * w), 'Tail2': (0, 0, .35 * w), 'Tail3': (0, 0, .40 * w), 'Tail4': (0, 0, .40 * w)}
def snort(u):
    """噴氣：頭頸前伸放低，鼻子快速抖幾下"""
    n = key((0, 0), (.25, .17), (.62, .14), (1, 0))(u); e = np.exp(-((u - .46) / .17) ** 2) * np.sin(np.pi * u) ** 2; r = e * np.sin(TAU * 6 * u)
    return {'Neck1': (n, 0, 0), 'Neck2': (n * .8, 0, .02 * r), 'Neck3': (n * .4, 0, .05 * r), 'Head': (-n * .9 - .08 * e, 0, .14 * r), 'Ear.L': (-.30 * np.sin(np.pi * u) ** 2, 0, .25 * r), 'Ear.R': (-.30 * np.sin(np.pi * u) ** 2, 0, .25 * r)}
def walk(stride=1.75, lift=1.):
    g = Gait(); p = PH; a = g.a; g.by = -.012 + .008 * np.cos(2 * TAU * (p - .1)); nod = .05 * np.cos(2 * TAU * (p - .30))
    for n, v in (('Neck1', .10), ('Neck2', .08), ('Neck3', .05), ('Head', .02)): a[n] = v + nod
    a['Ear.L'] = a['Ear.R'] = a['Head'] * 1; tail(g, 0, .05, .2)
    for (kd, ld), t in {('H', 0): 0., ('F', 0): .25, ('H', 1): .5, ('F', 1): .75}.items():
        d = .62; x = stride * d; zc = .47 if kd == 'F' else -.60; z_td = zc + .52 * x; zb = z_td - x; h = (.17 if kd == 'F' else .11) * (lift if kd == 'F' else 1 + (lift - 1) * .6)
        sw = [(.18, zb + .02, h * .85, .85), (.45, zc - .02, h, .75), (.75, z_td - .10, h * .6, -.05), (.92, z_td + .015, .025, -.14)]
        s = 1 if kd == 'F' else 0; ref = [curve((0, -.2), (d, .22), (.8, 0))] * (3 if s else 2) + [curve((0, -.2), (d, .25), (.78, .75 if s else .2), (.92, -.05))] + [curve((0, -.2), (d, .4), (.78, .9), (.92, 0))] * 2
        if not s: ref = ref[:2] + [curve((0, -.2), (d, .25), (.78, .3), (.92, -.2))] + ref[-2:]
        g.legs[kd, ld] = foot_path(t, d, stride, z_td, sw, .55), ref
    return g
def trot(stride=2.9):
    """對角兩腿同時著地，中間騰空兩次"""
    g = Gait(); p = PH; a = g.a; g.by = -.018 + .026 * np.cos(2 * TAU * (p - .44)); nod = .025 * np.cos(2 * TAU * (p - .2)); a['Pelvis'] = .02 * np.cos(2 * TAU * (p - .1))
    for n, v in (('Neck1', -.10), ('Neck2', -.03), ('Neck3', .03), ('Head', .10)): a[n] = v + nod
    a['Ear.L'] = a['Ear.R'] = a['Head'] * 1; tail(g, .30, .05, .2)
    for (kd, ld), t in {('H', 0): 0., ('F', 1): .01, ('H', 1): .5, ('F', 0): .51}.items():
        d = .38; x = stride * d; f = kd == 'F'; zc = .45 if f else -.56; z_td = zc + .52 * x; zb = z_td - x; h = .30 if f else .21
        sw = [(.14, zb - .04, h * .55, 1.1), (.40, zc - .04, h, 1.5 if f else 1.1), (.68, z_td - .10, h * .80, .35), (.90, z_td + .05, .06, -.18)]
        ref = [curve((0, -.2), (d, .22), (.7, -.1)), curve((0, -.3), (d, .28), (.7, -.45)), curve((0, -.3), (d, .32), (.68, -.75), (.88, -.45)), curve((0, -.3), (d, .32), (.55, 1.2), (.72, .7), (.90, -.3)), curve((0, -.5), (d, .4), (.55, 1.8), (.72, 1.1), (.92, -.3)), curve((0, 0), (d, .3), (.55, 1.7), (.72, 1.0), (.92, -.15))] if f else \
            [curve((0, -.35), (d, .32), (.7, -.42)), curve((0, -.2), (d, .25), (.62, .55), (.9, 0)), curve((0, -.35), (d, .32), (.65, -.45)), curve((0, -.4), (d, .4), (.62, .9), (.9, -.2)), curve((0, 0), (d, .45), (.62, 1.2), (.9, 0))]
        g.legs[kd, ld] = foot_path(t, d, stride, z_td, sw, .6), ref
    return g
def canter(stride=4.6):
    """三拍：後側後腿 → 對角兩腿 → 領先前腿，之後騰空"""
    g = Gait(); p = PH; a = g.a; g.by = -.022 + wave(p, .038, .92); pit = -wave(p, .055, .12); a['Body'] = pit; a['Loin'] = pit - wave(p, .035, .95); a['Pelvis'] = pit - wave(p, .085, .95) - .01; a['Chest'] = pit + wave(p, .01, .95); nod = wave(p, .06, .50)
    for n, v in (('Neck1', .06), ('Neck2', .08), ('Neck3', .08), ('Head', .02)): a[n] = v + nod * (.6 if n == 'Head' else 1)
    a['Ear.L'] = a['Ear.R'] = a['Head'] - .10; tail(g, .42, .08, .3)
    for (kd, ld), t in {('H', 0): 0., ('H', 1): .26, ('F', 0): .28, ('F', 1): .55}.items():
        d = .295; x = stride * d; f = kd == 'F'; zc = .42 if f else -.54; z_td = zc + .52 * x + (.02 if ld else 0); zb = z_td - x; h = .38 if f else .30
        sw = [(.13, zb - .08, h * .5, 1.2), (.37, zb + .24, h, 1.9 if f else 1.4), (.62, zc + .22, h * .9, 1.0 if f else .7), (.84, z_td + .06, h * .45, .05), (.95, z_td + .08, .05, -.18)]
        ref = [curve((0, -.16), (d, .16), (.7, -.15)), curve((0, -.32), (d, .32), (.7, -.5)), curve((0, -.38), (d, .42), (.42, .1), (.65, -.8), (.87, -.6)), curve((0, -.38), (d, .42), (.48, 1.5), (.66, .8), (.88, -.35)), curve((0, -.6), (d, .45), (.48, 2.1), (.68, 1.3), (.9, -.35)), curve((0, 0), (d, .3), (.48, 2.0), (.68, 1.2), (.9, -.2))] if f else \
            [curve((0, -.40), (d, .40), (.45, .1), (.72, -.45)), curve((0, -.28), (d, .28), (.5, .6), (.75, .1)), curve((0, -.40), (d, .40), (.48, .1), (.72, -.55)), curve((0, -.5), (d, .45), (.5, 1.0), (.75, .1)), curve((0, 0), (d, .5), (.5, 1.4), (.75, .4))]
        g.legs[kd, ld] = foot_path(t, d, stride, z_td, sw, .7), ref
    return g
def idle():
    g = Gait(); p = PH; a = g.a; g.by = wave(p, .003, .3)
    for n, v in (('Neck1', .015), ('Neck2', .02), ('Neck3', .025), ('Head', .03)): a[n] = wave(p, v, .4)
    a['Ear.L'] = a['Head'] + wave(p, .12, .2); a['Ear.R'] = a['Head'] + wave(p, .12, .7); tail(g, 0, .03, .1)
    for kd in 'FH':
        for ld in (0, 1):
            z = (SOLE_F if kd == 'F' else SOLE_H)[2]; o = np.ones(N); g.legs[kd, ld] = (z * o, 0 * o, 0 * o, o > 0, PH), [lambda u: 0.] * (6 if kd == 'F' else 5)
    return g
def rest():
    Q = np.zeros((2, len(J), 4)); Q[..., 3] = 1; T = np.array([[np.array(q, float) - (np.array(JOINTS[p][2]) if p >= 0 else 0) for _, p, q in JOINTS]] * 2); return Q, T
def pose(d):
    """疊加姿勢：{骨骼: (軸, 局部角)}，相對靜止姿勢"""
    Q, T = rest()
    for n, (ax, r) in d.items(): i = NAMES.index(n); Q[:, i] = 0; Q[:, i, 'xyz'.index(ax)] = np.sin(r / 2); Q[:, i, 3] = np.cos(r / 2)
    return .1, Q, T
def bump(c, up, dn):
    """只發生一次的平滑起伏，c = 峰值時刻（週期）"""
    d = PH - c; x = np.where(d < 0, -d / up, d / dn); return np.where(x < 1, (1 + np.cos(np.pi * np.minimum(x, 1))) / 2, 0)
def stumble(stride, df, dh, k=1., lift=1.):
    """兩個週期：後側前腿來不及伸出、折在身下 → 前身下沉 → 第二個週期撐回來。首尾與一般奔跑完全相同。需先 cycles(2)。"""
    g = gallop(stride, df, dh, k, lift); a = g.a; d = bump(.66, .42, .75); g.by = g.by - .30 * d - .05 * bump(1.55, .3, .4)
    p = .20 * bump(.60, .38, .5) - .10 * bump(1.18, .4, .6)
    for n in ('Body', 'Loin', 'Pelvis', 'Chest'): a[n] = a[n] + p
    dive = bump(.55, .35, .45); fling = bump(1.02, .38, .75)
    for n, x, y in (('Neck1', .42, -.62), ('Neck2', .40, -.72), ('Neck3', .30, -.70), ('Head', .10, -.42), ('Ear.L', -.3, -.6), ('Ear.R', -.3, -.6)): a[n] = a[n] + x * dive + y * fling
    for i in range(4): a['Tail%d' % (i + 1)] = a['Tail%d' % (i + 1)] + .5 * bump(.7, .4, .8)
    (z, y, h, st, u), ref = g.legs['F', 0]; z, y, h, st = z.copy(), y.copy(), h.copy(), st.copy(); w = (PH > .0) & (PH < .95)
    t0, t1 = .06, .92; q = np.clip((PH - t0) / (t1 - t0), 0, 1)  # 第一次該著地時蹄尖拖在身下
    i0, i1 = int(t0 * 60), int(t1 * 60); f = CubicSpline([t0, .30, .50, .70, t1], [z[i0], .20, -.12, -.42, z[i1]], bc_type=((1, (z[i0 + 1] - z[i0 - 1]) * 30), (1, (z[i1 + 1] - z[i1 - 1]) * 30)))
    fy = CubicSpline([t0, .30, .50, .70, t1], [y[i0], .13, .10, .26, y[i1]], bc_type=((1, (y[i0 + 1] - y[i0 - 1]) * 30), (1, (y[i1 + 1] - y[i1 - 1]) * 30))); m = (PH >= t0) & (PH <= t1)
    z[m] = f(PH[m]); y[m] = np.maximum(fy(PH[m]), .03); h[m] = np.interp(PH[m], [t0, .3, .5, .7, t1], [h[i0], 1.5, 1.7, 1.9, h[i1]]); st[m] = False; uu = u.copy(); uu[m] = np.interp(PH[m], [t0, .33, .6, t1], [u[i0], u[i0] + .02, .40 + .0, u[i1]]) if u[i0] < u[i1] else u[m]
    g.legs['F', 0] = (z, y, h, st, uu), ref; return g
def jump(stride, df, dh, k=1., lift=1.):
    """三個週期：0–0.69 與一般奔跑相同 → 後腳並蹬 (1.0–1.24) → 騰空，1.45 在障礙正上方 → 前腳著地 (1.62、1.76) → 第三步恢復。需先 cycles(3)。"""
    g = gallop(stride, df, dh, k, lift); a = g.a; g.by = g.by - .07 * bump(.92, .35, .25) + .40 * bump(1.42, .46, .42) - .09 * bump(1.98, .25, .4)
    p = -.27 * bump(1.12, .36, .36) + .24 * bump(1.68, .32, .42)
    for n in ('Body', 'Loin', 'Pelvis', 'Chest'): a[n] = a[n] + p
    a['Pelvis'] = a['Pelvis'] + .16 * bump(1.32, .2, .3) - .10 * bump(1.0, .25, .2)
    for n, q, r, w in (('Neck1', -.30, .22, -.30), ('Neck2', -.32, .20, -.34), ('Neck3', -.26, .14, -.32), ('Head', -.10, .16, -.16)): a[n] = a[n] + q * bump(1.02, .35, .3) + r * bump(1.42, .3, .28) + w * bump(1.80, .3, .5)
    for n in ('Ear.L', 'Ear.R'): a[n] = a[n] + .7 * bump(1.0, .5, .5)
    for i in range(4): a['Tail%d' % (i + 1)] = a['Tail%d' % (i + 1)] + (.35 - .15 * i) * bump(1.45, .4, .6)
    dist = lambda t: stride * np.asarray(t, float)
    TD = {('F', 0): ([.33, 1.62, 2.33], [0, .0, 0]), ('F', 1): ([.505, 1.76, 2.505], [0, .03, 0]), ('H', 0): ([0, 1.0, 2.02, 3.], [0, .08, .06, 0]), ('H', 1): ([.12, 1.06, 2.13, 3.12], [0, .08, .05, 0])}
    for key, (tds, dz) in TD.items():
        t, d, zt, sw, off = g.meta[key]; _, ref = g.legs[key]; base = g.legs[key][0]
        up = [[(s, z, 0, y * m, h) for s, z, _, y, h in sw] for m in (1, 1, 1, 1)]
        if key[0] == 'F':
            up[0] = [(.12, -.10, 0, .30, 1.35), (.30, .10, 0, .74, 2.1), (.50, .62, 0, 1.12, 2.0), (.68, .86, 0, 1.10, 1.5), (.86, 1.10, 0, .62, .15), (.95, 1.09, 0, .22, -.2)]
            up[1] = [(s, z, 0, y * .72, h * .9) for s, z, _, y, h in sw]
        else: up[1] = [(.12, -.16, 0, .34, 1.35), (.32, .08, 0, .92, 2.0), (.52, .45, 0, 1.02, 1.8), (.72, .86, 0, .62, .6), (.90, 1.08, 0, .20, -.1)]
        n = len(tds); P = multi_path(tds, [d] * n, [zt + q for q in dz], up, off, dist)
        P = [np.where((PH < tds[0] + d) | (PH >= tds[-1] if key[0] == 'F' else False), b, x) for x, b in zip(P, base)]
        P[3] = P[3].astype(bool); g.legs[key] = tuple(P), ref
    return g
S0, S1, KS = 1.6, .88, 5   # 出閘：第 τ 步的步幅 = S0 + S1 τ，第 5 步結束時為 6.0 m
def sdist(t): t = np.asarray(t, float); return np.where(t < KS, S0 * t + S1 * t * t / 2, S0 * KS + S1 * KS ** 2 / 2 + 6. * (t - KS))
def start():
    """從站姿衝出，五個漸長的步伐後接到步幅 6.0 m 的奔跑。以前進距離驅動。需先 cycles(6)，最後一個週期只用來銜接。"""
    g = gallop(*STRIDES['xquick']); a = g.a; g.pin = True; e = np.clip(PH / 2.2, 0, 1); e = e * e * (3 - 2 * e); low = bump(.55, .5, 2.2)
    g.by = g.by * e - .09 * bump(.16, .16, .5) - .05 * low; g.bz = -.13 * bump(.10, .10, .35)
    p = -.17 * bump(.30, .28, .5) + .05 * bump(.95, .4, .5)
    for n in SPINE:
        if n != 'Root': a[n] = a[n] * e
    for n in ('Body', 'Loin', 'Pelvis', 'Chest'): a[n] = a[n] + p
    a['Pelvis'] = a['Pelvis'] - .16 * bump(.14, .14, .3) + .12 * bump(.45, .25, .3)
    for n, q in (('Neck1', .16), ('Neck2', .14), ('Neck3', .10), ('Head', -.06)): a[n] = a[n] - .12 * bump(.18, .18, .3) + q * bump(.9, .6, 1.6)
    for n in ('Ear.L', 'Ear.R'): a[n] = a[n] - .5 * bump(.4, .4, 2.)
    for i in range(4): a['Tail%d' % (i + 1)] = a['Tail%d' % (i + 1)] + .5 * bump(.35, .3, 1.)
    for key, (t, d, zt, sw, off) in g.meta.items():
        F = key[0] == 'F'; zc = .36 if F else -.53; frac = .53 if F else .50; tds = [t + i for i in range(0 if F else 1, 7)]; du = []; zs = []
        for q in tds:
            x = lambda w: sdist(q + w) - sdist(q); want = min(1.13, .72 + .10 * q); w = d if q >= KS - .01 else np.interp(want, x(np.linspace(0, .6, 200)), np.linspace(0, .6, 200)); du.append(w); zs.append(zt if q >= KS - .01 else zc + frac * x(w) + (.03 if key[1] else 0))
        up = [[(s, z, 0, y * np.interp(i, [0, 3], [.62, 1.]), h * np.interp(i, [0, 3], [.8, 1.])) for s, z, _, y, h in sw] for i in range(8)]
        z0 = (SOLE_F if F else SOLE_H)[2]; lo = {('F', 0): .10, ('F', 1): .15, ('H', 0): .36, ('H', 1): .41}[key]
        g.legs[key] = multi_path(tds, du, zs, up, off, sdist, (z0, lo)), g.legs[key][1]
    return g
STRIDES = dict(xquick=(6.0, .190, .190, .78, 1.12), xlong=(8.0, .175, .175, 1.22, .92), quick=(6.5, .185, .185, .85, 1.08), std=(7.1, .180, .180, 1., 1.), long=(7.6, .178, .178, 1.15, .94))
def angles(clip): return 2 * np.arctan2(clip[1][..., 0], clip[1][..., 3])
def styles():
    """疊加在奔跑上的個性與狀態：抬膝高低、全力衝刺、疲勞。都是與標準奔跑的角度差，同相位播放。
    抬膝只動騰空期的前腿；衝刺與疲勞連身體一起重新解算，著地蹄仍釘在地面。"""
    C = {}; s, df, dh, k, l = STRIDES['std']; p = np.r_[PH, 1.]
    for sd, m in (('L', False), ('R', True)):
        base, _ = bake(gallop(s, df, dh, k, l), m); A0 = angles(base); R0 = rest()[1][0]
        def diff(name, g, bones, mask=None):
            c, rep = bake(g, m); d = (angles(c) - A0 + np.pi) % (2 * np.pi) - np.pi
            if mask is not None: d = d * mask
            keep = [n for n in NAMES if n in bones]; Q = np.zeros_like(c[1]); Q[..., 0] = np.sin(d / 2); Q[..., 3] = np.cos(d / 2); C['%s_%s-loop' % (name, sd)] = (SEC, Q, R0 + c[2] - base[2], keep); print(name, sd, rep)
        fore = [n + x for n, _ in FORE for x in ('.L', '.R')]; legs = fore + [n + x for n, _ in HIND for x in ('.L', '.R')]; M = np.zeros((N + 1, len(J)))
        for ld, t in ((0, .33), (1, .505)):
            u = (p - t) % 1.; w = np.clip((u - .215) / .10, 0, 1) * np.clip((.985 - u) / .10, 0, 1); w = w * w * (3 - 2 * w)
            for n, _ in FORE: M[:, NAMES.index(n + ('.R' if (ld == 1) == m else '.L'))] = w
        diff('knee_high', gallop(s, df, dh, k, 1.60), fore, M); diff('knee_low', gallop(s, df, dh, k, .34), fore, M)
        spine = ['Body', 'Loin', 'Pelvis', 'Neck1', 'Neck2', 'Neck3', 'Head', 'Tail1', 'Tail2', 'Tail3', 'Tail4']
        diff('effort', gallop(s, df, dh, k * 1.6, 1.04, 1.12, drop=EFFORT_DROP, nod=2.0, neck=.17, head=-.16, tail_=1.15), spine + legs)
        diff('fatigue', gallop(s, df, dh, k * .35, .90, .66, drop=FATIGUE_DROP, nod=3.4, peak=.60, neck=-.06, head=.24, croup=.06, tail_=.25), spine + legs)
    return C
EFFORT_DROP, FATIGUE_DROP = .050, .015   # 同 horse_visual.gd，騎師要跟著降低
def clips():
    C = styles()
    for n, (s, df, dh, k, l) in STRIDES.items():
        for sd, m in (('L', False), ('R', True)):
            C['gallop_%s_%s-loop' % (sd, n)], rep = bake(gallop(s, df, dh, k, l), m)
        print('gallop', n, '著地/騰空最大誤差 mm', rep)
    cycles(2)
    for n in ('xquick', 'std', 'xlong'):
        for sd, m in (('L', False), ('R', True)): C['stumble_%s_%s' % (sd, n)], rep = bake(stumble(*STRIDES[n]), m)
        print('stumble', n, rep)
    cycles(3)
    for n in ('xquick', 'std', 'xlong'):
        for sd, m in (('L', False), ('R', True)): C['jump_%s_%s' % (sd, n)], rep = bake(jump(*STRIDES[n]), m)
        print('jump', n, rep)
    cycles(6)
    for sd, m in (('L', False), ('R', True)): (T, Q, P), rep = bake(start(), m); C['start_' + sd] = (2. * KS, Q[:60 * KS + 1], P[:60 * KS + 1])
    print('start', rep); cycles(1)
    C['trot-loop'], rep = bake(trot()); print('trot', rep)
    for sd, m in (('L', False), ('R', True)): C['canter_%s-loop' % sd], rep = bake(canter(), m)
    print('canter', rep); C['walk-loop'], rep = bake(walk()); print('walk', rep); C['walk_proud-loop'], rep = bake(walk_proud()); print('walk_proud', rep)
    for sd, s in (('L', 1), ('R', -1)): C['walk_side_%s-loop' % sd], rep = bake(walk_side(s)); print('walk_side', rep)
    C['add_toss'] = one_shot(1.6, 96, toss); C['add_snort'] = one_shot(1.3, 78, snort)
    C['idle-loop'], rep = bake(idle()); print('idle', rep)
    x = lambda **k: pose({a.replace('_', '.'): ('x', v) for a, v in k.items()})
    C['add_head_low'] = x(Neck1=.22, Neck2=.10, Neck3=.05, Head=-.12); C['add_head_high'] = x(Neck1=-.30, Neck2=-.14, Neck3=-.05, Head=.22)
    C['add_ears_fwd'] = x(Ear_L=.45, Ear_R=.45); C['add_ears_back'] = x(Ear_L=-.75, Ear_R=-.75)
    y = lambda s: pose({n: ('y', s * v) for n, v in (('Neck1', .14), ('Neck2', .16), ('Neck3', .16), ('Head', .22))}); C['add_look_left'] = y(1); C['add_look_right'] = y(-1)
    return C
