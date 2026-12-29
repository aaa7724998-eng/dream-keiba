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
    def __init__(s): s.a = {n: np.zeros(N) for n in SPINE}; s.by = np.zeros(N); s.bz = np.zeros(N); s.legs = {}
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

def solve_leg(chain, sole, base, base_a, path, ref, lim, par):
    """整個週期的平面 IK。base: 第一個關節的世界位置"""
    z, y, h, st, u = path; n = len(chain); off = [np.array(chain[i + 1][1][1:]) - np.array(chain[i][1][1:]) for i in range(n - 1)] + [np.array(sole[1:]) - np.array(chain[-1][1][1:])]
    tgt = np.stack([y, z], 1); R = np.array([[f(v) for v in u] for f in ref]).T  # 參考絕對角 (N, n)
    wt = np.where(st, 60., 14.)[:, None]; near = st | (u > .97)
    def fk(A):
        p = base.copy()
        for i in range(n): p = p + rx(np.tile(off[i], (N, 1)), A[:, i])
        return p
    def res(x):
        A = x.reshape(N, n); o = [(wt * (fk(A) - tgt)).ravel(), (np.where(near, 12., 1.)[:, None] * (A[:, -1:] - h[:, None])).ravel(), (.55 * (A - R)).ravel()]
        o.append((2.2 * (np.roll(A, 1, 0) + np.roll(A, -1, 0) - 2 * A)).ravel())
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
    P = g.spine(); abs_a = {n: g.a[n] for n in SPINE}; rep = []
    for (kind, lead), (path, ref) in g.legs.items():
        ch, sole, lim, par = (FORE, SOLE_F, LIM_F, 'Chest') if kind == 'F' else (HIND, SOLE_H, LIM_H, 'Pelvis')
        base = P[par] + rx(np.tile((np.array(ch[0][1]) - POS[par])[1:], (N, 1)), g.a[par])
        A, e, e2 = solve_leg(ch, sole, base, g.a[par], path, ref, lim, kind == 'H'); rep.append((kind + str(lead), round(e * 1000, 1), round(e2 * 1000)))
        sd = '.R' if (lead == 1) == mirror else '.L'  # 預設左領先
        for i, (n, _) in enumerate(ch): abs_a[n + sd] = A[:, i]
    Q = np.zeros((N + 1, len(J), 4)); T = np.zeros((N + 1, len(J), 3))
    for i, (n, pi, q) in enumerate(JOINTS):
        r = abs_a[n] - (abs_a[NAMES[pi]] if pi >= 0 else 0); r = np.r_[r, r[0]]; Q[:, i, 0] = np.sin(r / 2); Q[:, i, 3] = np.cos(r / 2)
        T[:, i] = np.array(q, float) - (np.array(JOINTS[pi][2]) if pi >= 0 else 0)
    b = NAMES.index('Body'); T[:, b, 1] += np.r_[g.by, g.by[0]]; T[:, b, 2] += np.r_[g.bz, g.bz[0]]
    return (SEC, Q, T), rep

def tail(g, base, amp, pk, spread=.35):
    for i, n in enumerate(('Tail1', 'Tail2', 'Tail3', 'Tail4')): g.a[n] = base * (1 - i * .08) + wave(PH, amp * (1 + i * .35), pk + i * .09)

def gallop_body(k):
    g = Gait(); p = PH; a = g.a
    g.by = -.035 + wave(p, .040, .86); pit = -wave(p, .045, .17); a['Body'] = pit
    a['Loin'] = pit - wave(p, .07 * k, .95); a['Pelvis'] = pit - wave(p, .17 * k, .95) - .03; a['Chest'] = pit + wave(p, .02, .95)
    nod = wave(p, .075, .50); a['Neck1'] = .36 + nod; a['Neck2'] = .33 + nod * 1.1; a['Neck3'] = .24 + nod; a['Head'] = -.20 + nod * .55
    a['Ear.L'] = a['Ear.R'] = a['Head'] - .55; tail(g, .72, .10, .3); return g
def gallop(stride, df, dh, k=1., lift=1.):
    g = gallop_body(k); td = {('H', 0): 0., ('H', 1): .12, ('F', 0): .33, ('F', 1): .505}
    for (kd, ld), t in td.items():
        if kd == 'F':
            zc = .36; x = stride * df; z_td = zc + .53 * x + (.03 if ld else -.02); zb = z_td - x
            sw = [(.12, zb - .13, .24, 1.35), (.34, zb + .20, .54 * lift, 2.15), (.56, zc + .30, .56 * lift, 1.55), (.78, z_td + .10, .38 * lift, .15), (.93, z_td + .13, .10, -.22)]
            ref = [curve((0, -.12), (df, .12), (.45, .12), (.7, -.2)), curve((0, -.35), (df, .35), (.4, .1), (.7, -.55)), curve((0, -.45), (df, .5), (.4, .1), (.62, -.85), (.85, -.75)),
                curve((0, -.45), (df, .5), (.42, 1.75), (.62, .9), (.85, -.4)), curve((0, -.65), (df * .5, -.55), (df, .5), (.42, 2.3), (.65, 1.4), (.87, -.4)), curve((0, 0), (df, .3), (.42, 2.3), (.65, 1.5), (.87, -.2))]
            g.legs[kd, ld] = foot_path(t, df, stride, z_td, sw, .75), ref
        else:
            zc = -.53; x = stride * dh; z_td = zc + .50 * x + (.05 if ld else 0); zb = z_td - x
            sw = [(.12, zb - .16, .22, 1.35), (.34, zb + .12, .50 * lift, 1.75), (.58, zc + .22, .44 * lift, .95), (.80, z_td + .08, .25, .05), (.94, z_td + .12, .07, -.18)]
            ref = [curve((0, -.45), (dh, .45), (.4, .15), (.7, -.5)), curve((0, -.35), (dh, .3), (.42, .7), (.7, .1)), curve((0, -.45), (dh, .45), (.42, .1), (.7, -.7)),
                curve((0, -.6), (dh, .5), (.42, 1.0), (.7, 0)), curve((0, 0), (dh, .5), (.42, 1.5), (.7, .4))]
            g.legs[kd, ld] = foot_path(t, dh, stride, z_td, sw, .8), ref
    return g
def walk(stride=1.75):
    g = Gait(); p = PH; a = g.a; g.by = -.012 + .008 * np.cos(2 * TAU * (p - .1)); nod = .05 * np.cos(2 * TAU * (p - .30))
    for n, v in (('Neck1', .10), ('Neck2', .08), ('Neck3', .05), ('Head', .02)): a[n] = v + nod
    a['Ear.L'] = a['Ear.R'] = a['Head'] * 1; tail(g, 0, .05, .2)
    for (kd, ld), t in {('H', 0): 0., ('F', 0): .25, ('H', 1): .5, ('F', 1): .75}.items():
        d = .62; x = stride * d; zc = .47 if kd == 'F' else -.60; z_td = zc + .52 * x; zb = z_td - x; h = .17 if kd == 'F' else .11
        sw = [(.18, zb + .02, h * .85, .85), (.45, zc - .02, h, .75), (.75, z_td - .10, h * .6, -.05), (.92, z_td + .015, .025, -.14)]
        s = 1 if kd == 'F' else 0; ref = [curve((0, -.2), (d, .22), (.8, 0))] * (3 if s else 2) + [curve((0, -.2), (d, .25), (.78, .75 if s else .2), (.92, -.05))] + [curve((0, -.2), (d, .4), (.78, .9), (.92, 0))] * 2
        if not s: ref = ref[:2] + [curve((0, -.2), (d, .25), (.78, .3), (.92, -.2))] + ref[-2:]
        g.legs[kd, ld] = foot_path(t, d, stride, z_td, sw, .55), ref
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
STRIDES = dict(xquick=(6.0, .190, .190, .78, 1.12), xlong=(8.0, .175, .175, 1.22, .92), quick=(6.5, .185, .185, .85, 1.08), std=(7.1, .180, .180, 1., 1.), long=(7.6, .178, .178, 1.15, .94))
def clips():
    C = {}
    for n, (s, df, dh, k, l) in STRIDES.items():
        for sd, m in (('L', False), ('R', True)):
            C['gallop_%s_%s-loop' % (sd, n)], rep = bake(gallop(s, df, dh, k, l), m)
        print('gallop', n, '著地/騰空最大誤差 mm', rep)
    cycles(2)
    for n in ('xquick', 'std', 'xlong'):
        for sd, m in (('L', False), ('R', True)): C['stumble_%s_%s' % (sd, n)], rep = bake(stumble(*STRIDES[n]), m)
        print('stumble', n, rep)
    cycles(1)
    C['walk-loop'], rep = bake(walk()); print('walk', rep); C['idle-loop'], rep = bake(idle()); print('idle', rep)
    x = lambda **k: pose({a.replace('_', '.'): ('x', v) for a, v in k.items()})
    C['add_head_low'] = x(Neck1=.22, Neck2=.10, Neck3=.05, Head=-.12); C['add_head_high'] = x(Neck1=-.30, Neck2=-.14, Neck3=-.05, Head=.22)
    C['add_ears_fwd'] = x(Ear_L=.45, Ear_R=.45); C['add_ears_back'] = x(Ear_L=-.75, Ear_R=-.75)
    y = lambda s: pose({n: ('y', s * v) for n, v in (('Neck1', .14), ('Neck2', .16), ('Neck3', .16), ('Head', .22))}); C['add_look_left'] = y(1); C['add_look_right'] = y(-1)
    return C
