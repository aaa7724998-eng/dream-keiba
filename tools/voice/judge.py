"""檢查錄音並打包。

  python judge.py 片段.json 工作資料夾 [--pack assets/voice]
  python judge.py 片段.json 工作資料夾 --part 0 4     # 分四份同時評分，最後再跑一次上面那行彙整
每個片段：語音辨識比對讀音、每拍秒數、音高是否在該級語氣的範圍、有沒有破音或拖長。
每次取分數最好的一次錄音；不合格的寫進 工作資料夾/retry.json，再跑 record.py 第 1、2… 次重錄。
需要 faster-whisper、pyopenjtalk-plus、numpy、ffmpeg。"""
import difflib, glob, json, os, subprocess, sys, wave
import numpy as np, pyopenjtalk
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from faster_whisper import WhisperModel

VERSION = 2
LEVEL = {"00": -21.5, "01": -20.0, "02": -18.0, "03": -16.5, "10": -20.5}      # 目標音量 dB
PITCH = {"00": (85, 185), "01": (100, 260), "02": (180, 390), "03": (230, 460), "10": (65, 160)}
MORA = {"00": (0.09, 0.24), "01": (0.09, 0.26), "02": (0.09, 0.30), "03": (0.10, 0.36), "10": (0.09, 0.24)}   # 每拍秒數
OK = 0.72

def helper():
    import importlib.util, types
    src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "record.py"), encoding="utf8").read()
    src = src.split("def trim")[0].replace("import numpy as np, soundfile as sf, torch\n", "")
    m = types.ModuleType("record"); m.__file__ = __file__; exec(src, m.__dict__); return m

def read(f, sr=None):
    w = wave.open(f); x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype("f4") / 32768; r = w.getframerate()
    if sr and sr != r:
        n = int(len(x) * sr / r)
        X = np.fft.rfft(x); x = np.fft.irfft(X[:n // 2 + 1], n).astype("f4") * n / len(x)
    return x, sr or r

SMALL = str.maketrans("", "", "、。！？!?,. 　・ー’'")
def yomi(t):
    for a, b in (("刃", "ヤイバ"), ("Mineyama", "ミネヤマ"), ("mineyama", "ミネヤマ"), ("開かない", "アカナイ")): t = t.replace(a, b)      # 聽寫時的同音字
    k = pyopenjtalk.g2p(t, kana=True).translate(SMALL)
    for a, b in (("ヲ", "オ"), ("ヅ", "ズ"), ("ヂ", "ジ")): k = k.replace(a, b)
    return k
def mora(t):
    k = pyopenjtalk.g2p(t, kana=True)
    return max(1, sum(c not in "、。！？ァィゥェォャュョ’' " for c in k))

def pitch(x):
    o = []
    for i in range(0, len(x) - 800, 320):
        w = x[i:i + 800] * np.hanning(800)
        if (w ** 2).mean() < 3e-4: continue
        a = np.correlate(w, w, "full")[799:]; k = int(np.argmax(a[32:230])) + 32
        if a[k] > 0.45 * a[0]: o.append(16000 / k)
    return float(np.median(o)) if o else 0.0

def score(cid, f, text, model):
    x, _ = read(f, 16000)
    s = len(x) / 16000
    heard = "".join(q.text for q in model.transcribe(np.concatenate([np.zeros(3200, "f4"), x, np.zeros(8000, "f4")]), language="ja", beam_size=3, condition_on_previous_text=False)[0])
    a, b = yomi(text), yomi(heard) if heard else ""
    like = difflib.SequenceMatcher(None, a, b, autojunk=False).ratio()
    pauses = text[:-1].count("、") + text[:-1].count("。") + text[:-1].count("！")
    per = max(0.0, s - 0.25 * pauses) / mora(text)
    f0 = pitch(x); why = []
    lo, hi = PITCH[cid[:2]]
    if not lo <= f0 <= hi: why.append("音高")
    lo, hi = MORA[cid[:2]]
    lo2 = lo + (0.015 if cid[2] == "1" else 0.0)
    if mora(text) <= 4: hi += 0.08
    if per < lo2: why.append("太快")
    if per > hi: why.append("太慢")
    if np.mean(np.abs(x) > 0.985) > 0.003: why.append("破音")
    return {"like": round(like, 3), "per": round(per, 3), "f0": round(f0), "sec": round(s, 3), "why": why, "heard": heard, "score": round(like - 0.25 * len(why), 3)}

if __name__ == "__main__":
    ids, work = json.load(open(sys.argv[1])), sys.argv[2]
    R = helper()
    part, parts = (int(sys.argv[4]), int(sys.argv[5])) if "--part" in sys.argv else (0, 1)
    memo_f = work + ("/scores_%d.json" % part if parts > 1 else "/scores.json")
    memo = {}
    for f in glob.glob(work + "/scores*.json"): memo.update(json.load(open(f)))
    ids = ids[part::parts]
    model = None; best = {}; none = 0
    for cid in ids:
        for k in range(12):
            f = R.path(work, cid, k)
            if not os.path.exists(f): continue
            key = "%s|%d|%d" % (cid, k, VERSION)
            old = memo.get("%s|%d|%d" % (cid, k, VERSION - 1))
            if key not in memo and old:
                like = difflib.SequenceMatcher(None, yomi(R.spoken(cid)), yomi(old["heard"]) if old["heard"] else "", autojunk=False).ratio()
                memo[key] = dict(old, like=round(like, 3), score=round(like - 0.25 * len(old["why"]), 3))
            if key not in memo:
                model = model or WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=max(1, os.cpu_count() // parts))
                memo[key] = score(cid, f, R.spoken(cid), model)
                if len(memo) % 50 == 0: json.dump(memo, open(memo_f, "w"), ensure_ascii=False)
            if cid not in best or memo[key]["score"] > best[cid][0]["score"]: best[cid] = (memo[key], f)
        none += cid not in best
    json.dump(memo, open(memo_f, "w"), ensure_ascii=False)
    if parts > 1: sys.exit()
    retry = [c for c in ids if c not in best or best[c][0]["score"] < OK]
    json.dump(retry, open(work + "/retry.json", "w"), ensure_ascii=False)
    print("片段 %d、未錄 %d、待重錄 %d" % (len(ids), none, len(retry)))
    for t in LEVEL:
        q = [best[c][0] for c in best if c[:2] == t]
        if q: print(t, len(q), "音高 %d　每拍 %.3f 秒　讀音吻合 %.2f" % (np.median([z["f0"] for z in q]), np.median([z["per"] for z in q]), np.mean([z["like"] for z in q])))
    for c in sorted((c for c in retry if c in best), key=lambda c: best[c][0]["score"])[:40]:
        z = best[c][0]; print("  ", c, z["score"], z["like"], z["per"], z["f0"], z["why"], z["heard"])
    if "--pack" in sys.argv:
        out = sys.argv[sys.argv.index("--pack") + 1]; os.makedirs(out, exist_ok=True); idx, blob = {}, bytearray()
        for c in ids:
            x, sr = read(best[c][1]); loud = x[np.abs(x) > 0.02]
            x = np.tanh(x * 10 ** (LEVEL[c[:2]] / 20) / np.sqrt((loud ** 2).mean()))
            b = subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "f32le", "-ar", str(sr), "-ac", "1", "-i", "-", "-af", "highpass=f=90", "-c:a", "libvorbis", "-q:a", "3",
                "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-serial_offset", "1", "-f", "ogg", "-"], input=x.astype("<f4").tobytes(), capture_output=True, check=True).stdout
            idx[c] = [len(blob), len(b), round(len(x) / sr, 3)]; blob += b
        open(out + "/ja.pack", "wb").write(blob)
        json.dump(idx, open(out + "/ja.json", "w"), ensure_ascii=False, separators=(",", ":"))
        print("打包", len(idx), "個", round(sum(v[2] for v in idx.values())), "秒", round(len(blob) / 1e6, 2), "MB")
