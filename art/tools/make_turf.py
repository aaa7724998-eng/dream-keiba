"""產生 art/course/turf.png：可無縫拼接的 512x512 貼圖。
R 草葉細節  G 柔和雲狀起伏（也用於天空的雲）  B 土粒"""
import sys, numpy as np
from PIL import Image
N = 512; rng = np.random.default_rng(3)
f = np.hypot(*np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N))
fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
def shaped(amp):
    x = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * amp).real
    r = x.ravel().argsort().argsort().reshape(N, N) / (N * N - 1)   # 均勻分布，方便在著色器裡用門檻控制比例
    return r
fbm = shaped(np.where(f > 0, 1 / np.maximum(f, 1) ** 1.75, 0))
# 草葉：許多方向的短線，用各向異性頻譜疊合
g = np.zeros((N, N))
for a in np.linspace(0.2, np.pi - 0.2, 7):
    u = fx * np.cos(a) + fy * np.sin(a); v = -fx * np.sin(a) + fy * np.cos(a)
    g = np.maximum(g, shaped(np.exp(-(u / 14) ** 2 - ((np.abs(v) - 60) / 45) ** 2)) ** 2)
g = (g - g.min()) / (g.max() - g.min())
grain = shaped(np.exp(-((f - 40) / 38) ** 2)) * 0.6 + shaped(np.exp(-((f - 12) / 9) ** 2)) * 0.4
im = np.stack([g, fbm, grain], -1)
Image.fromarray((im * 255).round().astype(np.uint8)).save(sys.argv[1], optimize=True)
