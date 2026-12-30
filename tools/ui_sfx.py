"""合成介面音效：python tools/ui_sfx.py assets/sfx"""
import sys, wave
import numpy as np
R = 22050
def note(f, d, a=.004, k=9.0, h=(1, .35, .12), at=0.0):
    t = np.arange(int(R * d)) / R
    x = sum(v * np.sin(2 * np.pi * f * (i + 1) * t) for i, v in enumerate(h)) * np.exp(-k * t) * np.minimum(1, t / a)
    return np.concatenate([np.zeros(int(R * at)), x])
def mix(*q):
    o = np.zeros(max(map(len, q)))
    for x in q: o[:len(x)] += x
    return o
def wood(f, d=.07):      # 敲木頭的短音
    t = np.arange(int(R * d)) / R
    n = np.random.default_rng(1).normal(size=len(t)) * np.exp(-260 * t) * .5
    return (np.sin(2 * np.pi * f * t * (1 + .3 * np.exp(-90 * t))) * np.exp(-60 * t) + n) * np.minimum(1, t / .001)
S = {
    "tap": wood(620), "back": wood(410),
    "main": mix(wood(700), note(784, .22, k=18), note(1175, .26, k=16, at=.05)),
    "up": mix(*[note(f, .35, k=9, at=i * .075) for i, f in enumerate([523, 659, 784, 1047])]),
    "win": mix(*[note(f, d, k=k, h=(1, .6, .4, .25, .1), at=a) for f, d, k, a in [(523, .2, 8, 0), (523, .2, 8, .14), (659, .2, 8, .28), (784, .5, 4, .42), (659, .3, 6, .72), (1047, 1.1, 3, .90), (784, 1.1, 3, .90), (523, 1.1, 3, .90)]]),
    "coin": mix(note(1568, .12, k=20), note(2093, .5, k=9, at=.07), note(1568, .12, k=20, at=.2), note(2093, .5, k=9, at=.27)),
    "bad": mix(note(330, .3, k=8), note(262, .5, k=6, at=.18)),
}
for n, x in S.items():
    x = np.concatenate([x / np.abs(x).max() * .7, np.zeros(200)])
    x[-400:] *= np.linspace(1, 0, 400)
    w = wave.open(f"{sys.argv[1]}/ui_{n}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
    w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()
