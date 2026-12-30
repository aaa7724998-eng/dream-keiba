"""用 CC0 的真實錄音製作現場音效與馬房環境音，寫到 assets/sfx。需要 ffmpeg 與 numpy。

  python tools/race_sfx.py 素材資料夾      # 缺少的素材會從 Freesound 下載（公開試聽檔）

素材全部是 CC0（公眾領域），清單與作者見 assets/sfx/CREDITS.md。
"""
import os, re, subprocess, sys, urllib.request, wave
import numpy as np

RATE, OUT = 32000, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sfx")
work = sys.argv[1]

def load(i):
    f = "%s/%d.mp3" % (work, i)
    if not os.path.exists(f):
        page = urllib.request.urlopen("https://freesound.org/s/%d/" % i).read().decode()
        assert "publicdomain/zero/1.0" in page, "%d 不是 CC0" % i
        urllib.request.urlretrieve(re.search(r"https://cdn\.freesound\.org/previews/[^\"]*-hq\.mp3", page)[0], f)
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", f, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], stdout=subprocess.PIPE, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)

def cut(i, a, b): return load(i)[int(a * RATE):int(b * RATE)].copy()
def rms(x): return np.sqrt(np.mean(x ** 2)) + 1e-9
def level(x, db): return x * 10 ** (db / 20) / rms(x)

def band(x, lo, hi):
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    g = 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** 6) / np.sqrt(1 + (f / hi) ** 6)
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))

def even(x, sec=1.5, k=0.8):
    """把忽大忽小拉平，循環播放時才不會聽出重複"""
    n = int(sec * RATE)
    p = np.pad(x ** 2, (n, n), mode="reflect"); c = np.cumsum(p)
    e = np.sqrt((c[2 * n:] - c[:-2 * n]) / (2 * n))[:len(x)] + 1e-6
    return x * (rms(x) / e) ** k

def loop(x, fade=1.5):
    """結尾淡入開頭，接縫聽不出來"""
    n = int(fade * RATE); k = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
    return y

def fade(x, a, b):
    a, b = int(a * RATE), int(b * RATE)
    x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b) ** 1.5
    return x

def fit(*xs):
    n = min(map(len, xs)); return sum(x[:n] for x in xs)

def save(name, x, db):
    x = level(x, db); x = np.tanh(x / 0.9) * 0.9      # 只壓最尖的峰
    w = wave.open("%s/%s.wav" % (OUT, name), "wb"); w.setparams((1, 2, RATE, 0, "NONE", ""))
    w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()
    print("%-9s %5.1f 秒 %6.1f dB 峰值 %.2f" % (name, len(x) / RATE, 20 * np.log10(rms(x)), abs(x).max()))

murmur = fit(level(even(cut(834339, 3, 37)), -20), level(even(cut(634880, 3, 28)), -20), level(np.roll(even(cut(634880, 3, 28)), 9 * RATE), -24))
save("murmur", loop(band(murmur[:22 * RATE], 120, 7000), 2.0), -19)
roar = fit(level(even(cut(649156, 1, 25), 1.0), -18), level(even(cut(397434, 1, 19), 1.0), -22))
save("roar", loop(band(roar, 110, 9000), 2.0), -14)
save("rain", loop(band(even(cut(392980, 0.3, 9.3)), 200, 12000)), -20)
herd = fit(level(even(cut(583261, 0.4, 10.6), 0.8), -20), level(even(cut(479799, 11, 22.5), 0.8), -23))
save("hooves", loop(band(herd, 45, 8000), 0.8), -17)
save("gasp", fade(band(cut(264376, 0, 2.6), 120, 9000), 0.12, 1.4), -17)
gate = cut(880543, 0, 2.7); k = max(0, int(np.argmax(abs(gate))) - int(0.03 * RATE)); gate = gate[k:k + int(0.9 * RATE)]
save("gate", fade(gate, 0.004, 0.5), -18)
save("stable", loop(band(even(cut(510915, 60, 89), 3.0, 0.5), 90, 9000), 3.0), -30)
# 馬房裡偶爾聽到的聲音
save("snort_a", fade(band(cut(437111, 4.2, 5.4), 90, 9000), 0.08, 0.4), -22)
save("snort_b", fade(band(cut(437111, 6.1, 6.68), 90, 9000), 0.08, 0.12), -22)
save("neigh", fade(band(cut(347036, 1.2, 3.8), 200, 10000), 0.05, 0.5), -21)
