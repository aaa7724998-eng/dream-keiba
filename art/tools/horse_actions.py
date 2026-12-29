"""跌倒、倒地、起身。全部以「往左倒」製作再鏡射。位移由玩法端控制，片段只含高度與姿態。"""
import numpy as np
from chain3d import *
from horse_model import JOINTS, NAMES, POS, FORE, HIND, SOLE_F, SOLE_H
def leg(ch, sole, par, s, rad):
    m = np.array([s, 1, 1]); q = [np.array(c[1]) * m for c in ch]; sd = '.L' if s > 0 else '.R'; so = np.array(sole) * m
    J = [(ch[i][0] + sd, q[i] - (q[i - 1] if i else POS[par]), 'zx' if i == 0 else 'x') for i in range(len(ch))]; h = so - q[-1]; e = len(ch) - 1
    return Chain(J, [(i, np.zeros(3), r) for i, r in rad] + [(e, h + [0, .004, .055], 0), (e, h + [0, .004, -.05], 0), (e, h + [.05, .01, 0], 0), (e, h + [-.05, .01, 0], 0)], (e, h))
LEGS = {}
for s, sd in ((1, 'L'), (-1, 'R')):
    LEGS['F' + sd] = ('Chest', leg(FORE, SOLE_F, 'Chest', s, [(2, .085), (3, .046), (4, .046)])); LEGS['H' + sd] = ('Pelvis', leg(HIND, SOLE_H, 'Pelvis', s, [(1, .10), (2, .06), (3, .046)]))
def seq(names, axes, par): return [(n, POS[n] - POS[p], a) for n, p, a in zip(names, [par] + names[:-1], axes)]
NECK = Chain(seq(['Neck1', 'Neck2', 'Neck3', 'Head'], ['yx'] * 4, 'Chest'), [(1, np.zeros(3), .12), (2, np.zeros(3), .10), (3, np.array([0, 0, 0]), .09), (3, np.array([0, -.10, -.02]), .085), (3, np.array([0, -.22, .13]), .085), (3, np.array([0, -.38, .37]), .06)], (3, np.zeros(3)))
TAIL = Chain(seq(['Tail1', 'Tail2', 'Tail3', 'Tail4'], ['yx', 'yx', 'x', 'x'], 'Pelvis'), [(1, np.zeros(3), .05), (2, np.zeros(3), .05), (3, np.zeros(3), .045), (3, np.array([0, -.26, 0]), .02)], (3, np.zeros(3)))
# 局部角姿勢庫。前腿 [外展, 肩胛, 上臂, 前臂, 管, 繫, 蹄]，後腿 [外展, 股, 脛, 管, 繫, 蹄]；正 = 往後擺
F0 = [0] * 7; H0 = [0] * 6
F_KNEEL = [0, -.05, -.15, -.35, 2.1, .5, .3]; F_FOLD = [0, -.10, .10, -1.45, 2.55, .7, .3]; F_REACH = [0, -.15, -.35, -.35, .05, -.1, .1]; F_BACK = [0, .12, .30, .15, .5, .5, .3]
H_BACK = [0, .55, .15, .0, .4, .4]; H_FOLD = [0, -.75, 1.05, -1.75, .45, .3]; H_UNDER = [0, -.55, .45, -.75, .1, .1]
# 躺姿：下側腿 (左)、上側腿 (右)
LIE = dict(FL=[.02, -.05, -.10, -.45, .75, .35, .2], FR=[.30, .0, -.10, -.15, .45, .30, .2], HL=[.04, -.15, .30, -.35, .25, .2], HR=[.24, .05, .15, -.15, .20, .2])
NK_LIE = [.0, .30, .0, .12, .0, .05, .0, -.10]; TL_LIE = [.0, .25, .0, .1, .0, .0]
ROLL = -1.50

class Actions:
    def __init__(s, mesh):
        s.m = mesh; s.lift = None; tr = [NAMES.index(n) for n in ('Body', 'Loin', 'Pelvis', 'Chest')]; s.tv = np.where(mesh['W'][:, tr].sum(1) > .97)[0]
        t = np.zeros(2); L, X = s.solve(t, dict(roll=[(0, ROLL)]), {k: [(0, v)] for k, v in LIE.items()}, [(0, NK_LIE)], [(0, TL_LIE)]); s.lie = {k: v[0] for k, v in X.items()}; s.lie_clip = L
    def body(s, t, b):
        g = lambda k, d=0.: track(t, *b.get(k, [(0, d)])); M = R('y', g('yaw')) @ R('x', g('pitch')) @ R('z', g('roll'))
        L = dict(Body=M, Loin=R('x', g('loin')) @ R('y', g('bend')), Pelvis=R('x', g('pelvis')), Chest=R('x', g('chest')) @ R('y', -g('bend')))
        off = {'Loin': POS['Loin'] - POS['Body'], 'Chest': POS['Chest'] - POS['Body'], 'Pelvis': POS['Pelvis'] - POS['Loin']}
        W = {'Body': (M, np.zeros((len(t), 3)))}
        for n, p in (('Loin', 'Body'), ('Pelvis', 'Loin'), ('Chest', 'Body')): W[n] = (W[p][0] @ L[n], W[p][1] + ap(W[p][0], off[n]))
        # 軀幹碰地時由網格算出高度
        V = s.m['V'][s.tv]; low = np.zeros((len(t), len(V)))
        for n in W: w = s.m['W'][s.tv, NAMES.index(n)]; low += w * ((V - POS[n]) @ W[n][0][:, 1].T + W[n][1][:, 1]).T
        touch = -low.min(1) - .012 + (0 if s.lift is None else s.lift); y = np.maximum(g('y', 0), touch); pos = np.stack([g('x'), y, g('z')], 1)
        return L, {n: (a, p + pos) for n, (a, p) in W.items()}, pos
    def solve(s, t, body, legs, neck, tail, ends=(None, None), foot={}):
        L, W, pos = s.body(t, body); X = {}
        def fix(k, i): e = ends[i]; return None if e is None else (np.zeros_like(s.lie[k]) if e == 'rest' else s.lie[k])
        for k, (par, ch) in LEGS.items():
            kw = {}
            if k in foot: tg, w = foot[k]; kw = dict(target=tracks(t, tg), wt=track(t, *w), flat=track(t, *w) * .3)
            X[k] = ch.solve(*W[par], tracks(t, legs[k]), first=fix(k, 0), last=fix(k, 1), **kw); L |= ch.local(X[k])
        X['N'] = NECK.solve(*W['Chest'], tracks(t, neck), first=fix('N', 0) if 'N' in getattr(s, 'lie', {}) else None, last=fix('N', 1) if hasattr(s, 'lie') else None); L |= NECK.local(X['N'])
        X['T'] = TAIL.solve(*W['Pelvis'], tracks(t, tail), first=fix('T', 0) if hasattr(s, 'lie') else None, last=fix('T', 1) if hasattr(s, 'lie') else None); L |= TAIL.local(X['T'])
        return pack(t, JOINTS, L, 'Body', pos), X

    def fall_fwd(s):
        t = times(1.8)
        b = dict(y=[(0, 1.27), (.10, 1.20), (.24, .92), (.40, .55), (.7, .1), (1.8, 0)], pitch=[(0, .05), (.12, .16), (.30, .38), (.48, .40), (.75, .10), (1.0, 0), (1.8, 0)],
            roll=[(0, 0), (.35, -.10), (.60, -.45), (.95, -1.38), (1.10, -1.62), (1.35, -1.46), (1.6, ROLL), (1.8, ROLL)], yaw=[(0, 0), (.5, .06), (1., .16), (1.8, 0)],
            loin=[(0, .08), (.35, .10), (.8, -.12), (1.3, 0), (1.8, 0)], pelvis=[(0, .1), (.35, .16), (.8, -.10), (1.3, 0), (1.8, 0)])
        legs = dict(FL=[(0, F_REACH), (.14, F_KNEEL), (.40, F_FOLD), (.75, F_BACK), (1.05, [.05, .05, .1, -.3, .6, .4, .2]), (1.35, LIE['FL']), (1.8, LIE['FL'])],
            FR=[(0, F_BACK), (.18, F_KNEEL), (.42, F_FOLD), (.75, F_KNEEL), (1.05, [-.35, -.2, -.4, -.5, .5, .2, .1]), (1.4, LIE['FR']), (1.8, LIE['FR'])],
            HL=[(0, H_BACK), (.30, [0, .75, .1, .2, .7, .5]), (.60, [0, .2, .4, -.4, .4, .4]), (1.0, [.1, -.45, .5, -.6, .3, .3]), (1.4, LIE['HL']), (1.8, LIE['HL'])],
            HR=[(0, [0, .4, .3, -.1, .5, .4]), (.32, [0, .65, .2, .1, .7, .5]), (.62, [0, .1, .4, -.5, .4, .4]), (1.02, [-.40, -.55, .4, -.4, .2, .2]), (1.45, LIE['HR']), (1.8, LIE['HR'])])
        nk = [(0, [0, .36, 0, .0, 0, -.1, 0, -.4]), (.16, [0, .20, 0, -.05, 0, -.1, 0, -.35]), (.36, [0, -.15, 0, -.18, 0, -.15, 0, -.35]), (.60, [.05, .05, .05, -.05, .05, 0, .05, -.35]),
            (.95, [-.10, .15, -.12, .05, -.12, 0, -.1, -.2]), (1.15, [.06, .3, .06, .1, .05, .05, .05, -.1]), (1.45, NK_LIE), (1.8, NK_LIE)]
        tl = [(0, [0, .72, 0, 0, 0, 0]), (.35, [0, 1.3, 0, .3, .2, .1]), (.9, [.2, .7, .1, .2, .1, .1]), (1.4, TL_LIE), (1.8, TL_LIE)]
        return s.solve(t, b, legs, nk, tl, (None, 'lie'))[0]
    def fall_side(s):
        t = times(1.6)
        b = dict(y=[(0, 1.27), (.12, 1.22), (.28, .95), (.45, .45), (.6, .1), (1.6, 0)], pitch=[(0, .02), (.3, .08), (.6, .02), (1.6, 0)], roll=[(0, 0), (.12, -.18), (.30, -.72), (.50, -1.38), (.62, -1.62), (.85, -1.42), (1.1, ROLL), (1.6, ROLL)],
            yaw=[(0, 0), (.5, -.12), (1.1, 0), (1.6, 0)], bend=[(0, 0), (.4, .10), (.8, -.03), (1.2, 0), (1.6, 0)], pelvis=[(0, 0), (.3, -.12), (.9, 0), (1.6, 0)])
        legs = dict(FL=[(0, F_REACH), (.22, [-.35, -.1, -.2, -.2, .2, .2, .1]), (.50, [-.20, -.1, -.2, -.7, 1.0, .4, .2]), (.80, [.0, 0, 0, -.3, .5, .3, .2]), (1.1, LIE['FL']), (1.6, LIE['FL'])],
            FR=[(0, F_BACK), (.22, [-.45, -.1, -.3, -.6, .9, .4, .2]), (.52, [-.30, -.2, -.4, -.3, .4, .2, .1]), (.70, [-.5, -.15, -.3, -.2, .3, .2, .1]), (1.15, LIE['FR']), (1.6, LIE['FR'])],
            HL=[(0, H_UNDER), (.25, [-.40, -.3, .3, -.4, .2, .2]), (.52, [-.10, -.35, .5, -.7, .3, .2]), (.85, [0, -.05, .3, -.3, .3, .2]), (1.15, LIE['HL']), (1.6, LIE['HL'])],
            HR=[(0, H_BACK), (.25, [-.50, .0, .2, -.2, .3, .2]), (.52, [-.35, -.4, .4, -.5, .2, .2]), (.72, [-.5, -.3, .3, -.3, .2, .2]), (1.2, LIE['HR']), (1.6, LIE['HR'])])
        nk = [(0, [0, .36, 0, .0, 0, -.1, 0, -.4]), (.25, [-.12, .10, -.12, -.08, -.12, -.1, -.1, -.2]), (.50, [-.18, .12, -.18, 0, -.16, 0, -.14, -.15]), (.68, [.05, .25, .05, .1, .05, .05, .05, -.1]), (.90, [-.08, .3, -.06, .12, -.05, .05, -.03, -.1]), (1.2, NK_LIE), (1.6, NK_LIE)]
        tl = [(0, [0, .72, 0, 0, 0, 0]), (.35, [-.5, .8, -.2, .1, 0, 0]), (.7, [.2, .5, .2, .1, .1, .1]), (1.15, TL_LIE), (1.6, TL_LIE)]
        return s.solve(t, b, legs, nk, tl, (None, 'lie'))[0]
    def down(s):
        """循環：呼吸，偶爾抬頭。腿不動。"""
        t = times(4.0); T, Q, P = s.lie_clip; Q = np.repeat(Q[:1], len(t), 0); P = np.repeat(P[:1], len(t), 0); X = np.tile(s.lie['N'], (len(t), 1))
        up = track(t, (0, 0), (1.2, 0), (1.8, 1), (2.4, .85), (3.1, 0), (4, 0)); X[:, [0, 2, 4, 6]] -= up[:, None] * [.13, .13, .12, .10]
        br = .010 * (1 - np.cos(2 * np.pi * t / 2)); L = NECK.local(X)
        for n, M in L.items(): Q[:, NAMES.index(n)] = Rot.from_matrix(M).as_quat()
        i = NAMES.index('Chest'); Q[:, i] = Rot.from_matrix(R('y', -br)).as_quat(); return t[-1], Q, P
    def rise(s):
        t = times(3.8)
        b = dict(roll=[(0, ROLL), (.25, -1.52), (.85, -.42), (1.2, -.22), (1.75, -.10), (2.2, 0), (3.8, 0)], pitch=[(0, 0), (.6, .02), (1.0, -.05), (1.45, -.40), (1.75, -.46), (2.05, -.16), (2.35, .05), (2.7, 0), (3.8, 0)],
            y=[(0, 0), (1.7, .55), (1.95, .92), (2.2, 1.16), (2.45, 1.30), (2.65, 1.285), (2.9, 1.30), (3.8, 1.30)], loin=[(0, 0), (1.0, -.10), (1.75, -.12), (2.3, .04), (2.7, 0), (3.8, 0)], pelvis=[(0, 0), (1.0, -.12), (1.75, -.14), (2.3, .04), (2.7, 0), (3.8, 0)],
            z=[(0, 0), (1.2, 0), (1.75, -.10), (2.3, .06), (2.7, 0), (3.8, 0)])
        nk = [(0, NK_LIE), (.30, [-.22, .15, -.2, .0, -.18, 0, -.15, 0]), (.8, [-.05, -.25, -.05, -.1, -.05, 0, 0, .15]), (1.25, [0, -.35, 0, -.15, 0, -.05, 0, .2]), (1.7, [0, .0, 0, 0, 0, 0, 0, .05]), (2.0, [0, .50, 0, .2, 0, .05, 0, -.15]),
            (2.4, [0, .05, 0, 0, 0, 0, 0, 0]), (2.75, [0, -.05, 0, 0, 0, 0, 0, 0])]
        for i, tt in enumerate(np.arange(2.90, 3.45, .09)): a = (.16, -.16)[i % 2] * (1 - i * .1); nk.append((tt, [a * .6, .10, a, .05, a, 0, a * 1.3, 0]))
        nk += [(3.6, [0] * 8), (3.8, [0] * 8)]
        legs = dict(FL=[(0, LIE['FL']), (.45, [.0, -.1, 0, -1.1, 1.9, .6, .3]), (.8, F_FOLD), (1.1, [0, -.2, -.3, -.9, .7, .1, 0]), (1.6, F_REACH), (2.3, F0), (3.8, F0)], FR=[(0, LIE['FR']), (.45, [.1, -.1, 0, -.9, 1.6, .6, .3]), (.72, F_FOLD), (1.0, [0, -.2, -.3, -.9, .7, .1, 0]), (1.5, F_REACH), (2.3, F0), (3.8, F0)],
            HL=[(0, LIE['HL']), (.6, H_FOLD), (1.5, H_FOLD), (2.1, H_UNDER), (2.6, H0), (3.8, H0)], HR=[(0, LIE['HR']), (.7, [-.1, -.7, .95, -1.6, .4, .3]), (1.5, H_FOLD), (2.1, H_UNDER), (2.6, H0), (3.8, H0)])
        def step(x, z0, z1, a, l, h=.10): return [(0, [x, 0, z0]), (l, [x, 0, z0]), (l + .13, [x, h, (z0 + z1) / 2]), (l + .26, [x, 0, z1]), (3.8, [x, 0, z1])], [(0, 0), (a - .15, 0), (a, 45), (3.8, 45)]
        foot = dict(FL=step(.17, .98, SOLE_F[2], 1.30, 2.34), FR=step(-.17, .92, SOLE_F[2], 1.18, 2.52), HL=step(.15, -.22, SOLE_H[2], 1.72, 2.48), HR=step(-.15, -.30, SOLE_H[2], 1.62, 2.66))
        for k, x in (('FL', SOLE_F[0]), ('FR', -SOLE_F[0]), ('HL', SOLE_H[0]), ('HR', -SOLE_H[0])):
            tg, w = foot[k]; tg[-2][1][0] = tg[-1][1][0] = x
        tl = [(0, TL_LIE), (.8, [0, .3, 0, .1, 0, 0]), (2.0, [0, .5, 0, 0, 0, 0]), (2.8, [0] * 6), (3.0, [.25, 0, .2, 0, 0, 0]), (3.2, [-.25, 0, -.2, 0, 0, 0]), (3.5, [0] * 6), (3.8, [0] * 6)]
        return s.solve(t, b, legs, nk, tl, ('lie', 'rest'), foot)[0]
    def clips(s):
        C = {}
        body = np.where(~np.isin(s.m['W'].argmax(1), [NAMES.index('Tail%d' % i) for i in (1, 2, 3, 4)]))[0]
        for n, fn in (('fall_fwd', s.fall_fwd), ('fall_side', s.fall_side), ('down', s.down), ('rise', s.rise)):
            c = fn()
            if n != 'down':  # 腿肉可能比軀幹更低：把超出的量加回身體高度，再解一次
                ex = np.maximum(-skinned_low(c, JOINTS, s.m, body) - .024, 0); ex = np.max([np.r_[np.zeros(k), ex, np.zeros(4 - k)][2:-2] for k in range(5)], 0); ex = np.convolve(np.pad(ex, 2, 'edge'), np.ones(5) / 5, 'valid')
                ex[[0, -1]] = 0; s.lift = ex; c = fn(); s.lift = None
            low = skinned_low(c, JOINTS, s.m); print('%s %.1f s，最低頂點 %.0f mm (t=%.2f)' % (n, c[0], low.min() * 1000, low.argmin() / FPS)); lp = '-loop' if n == 'down' else ''
            C[n + '_L' + lp] = c; C[n + '_R' + lp] = mirror(c, JOINTS)
        return C
