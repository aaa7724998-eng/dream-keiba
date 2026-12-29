"""錄製日語播報（Qwen3-TTS，Apache-2.0）。以 ref/ 裡的參考錄音維持同一個人的聲音，每級語氣各有自己的參考錄音。

  python record.py 片段.json 工作資料夾 第幾次 [分片 總分片]
第 0 次錄全部；之後只錄 工作資料夾/retry.json 列出的片段。已錄過的會跳過，可中斷後續錄。
環境變數 QWEN_TTS：Qwen3-TTS-12Hz-0.6B-Base 的資料夾。需要 qwen-tts、soundfile。"""
import hashlib, json, os, re, sys
import numpy as np, soundfile as sf, torch

HERE = os.path.dirname(os.path.abspath(__file__))
REF = {
    "00": ("caster_0", "先頭はサクラフブキ。半馬身差でゴールデンスター。三番手にルビークイーン。"),
    "01": ("caster_1", "最後のコーナーに入ります。各馬の動きが激しくなってきた。先頭はまだ、サクラフブキ！"),
    "02": ("caster_2", "さあ、直線に向いた！外から、サンダーロード！サンダーロードが飛んできた！"),
    "03": ("caster_3", "並んだ、並んだ！サクラフブキ！サンダーロード！サクラフブキ、今、ゴールイン！"),
    "10": ("analyst", "このペースは速いですね。前の馬は、最後に苦しくなると思いますよ。"),
}

def kanji(n):
    n = int(n); s = ""
    for u, c in ((1000, "千"), (100, "百"), (10, "十"), (1, "")):
        d, n = divmod(n, u)
        if d:
            s += ("" if d == 1 and u > 1 else "〇一二三四五六七八九"[d]) + c
    return s

def spoken(cid):
    """編號 → 實際要念的文字。編號為「誰、激動程度、是否收尾、台詞」"""
    t = re.sub(r"\d+", lambda m: kanji(m[0]), cid[3:]).replace("馬身", "ばしん").replace("頭立て", "とうだて")
    return t if t[-1] in "、。！" else t + ("、" if cid[2] == "0" else ("。" if cid[1] == "0" else "！"))

def path(work, cid, k):
    return "%s/takes/%s_%d.wav" % (work, hashlib.md5(cid.encode()).hexdigest(), k)

def trim(x, sr):
    n = sr // 100
    e = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same"))
    g = np.where(e > max(e.max() * 0.03, 1e-4))[0]
    x = x[max(0, g[0] - n):g[-1] + 3 * n].copy()
    x[:n // 2] *= np.linspace(0, 1, n // 2)
    t = min(2 * n, len(x)); x[-t:] *= np.linspace(1, 0, t)
    return x

if __name__ == "__main__":
    from qwen_tts import Qwen3TTSModel
    ids, work, take = json.load(open(sys.argv[1])), sys.argv[2], int(sys.argv[3])
    part, parts = (int(sys.argv[4]), int(sys.argv[5])) if len(sys.argv) > 5 else (0, 1)
    if take:
        ids = json.load(open(work + "/retry.json"))
    os.makedirs(work + "/takes", exist_ok=True)
    torch.set_num_threads(int(os.environ.get("THREADS", 0)) or max(1, os.cpu_count() // parts))   # 同時跑幾份就要平分核心，否則會慢很多
    torch.manual_seed(100 * take + part)
    model = Qwen3TTSModel.from_pretrained(os.environ["QWEN_TTS"], device_map="cpu", dtype=torch.bfloat16, attn_implementation="sdpa")
    for tone, (ref, text) in REF.items():
        todo = sorted((c for c in ids if c[:2] == tone), key=lambda c: (len(spoken(c)), c))
        groups = [todo[i:i + 10] for i in range(0, len(todo), 10)][part::parts]
        prompt = None
        for g in groups:
            g = [c for c in g if not os.path.exists(path(work, c, take))]
            if not g:
                continue
            prompt = prompt or model.create_voice_clone_prompt(ref_audio="%s/ref/%s.flac" % (HERE, ref), ref_text=text)
            n = 30 + 5 * max(len(spoken(c)) for c in g)
            w, sr = model.generate_voice_clone(text=[spoken(c) for c in g], language=["Japanese"] * len(g), voice_clone_prompt=prompt, max_new_tokens=n)
            for c, x in zip(g, w):
                sf.write(path(work, c, take) + ".tmp", trim(np.asarray(x), sr), sr, format="WAV")
                os.replace(path(work, c, take) + ".tmp", path(work, c, take))
        print(tone, len(todo), "完成", flush=True)
