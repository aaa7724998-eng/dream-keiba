"""用 VOICEVOX 錄製日語播報，輸出 assets/voice/ja.pack（Ogg 接在一起）與 ja.json（{編號: [位置, 大小, 秒]}）。

用法：python3 tools/voice/make_voice.py 片段.json 輸出資料夾 [--kana] [--only 前幾個]
  片段.json 由 godot -s res://tools/voice/list.gd 產生。已錄過且設定沒變的片段會沿用 VOICEVOX_DIR/cache。
環境變數 VOICEVOX_DIR：內含 vvm/15.vvm（青山龍星）、vvm/4.vvm（玄野武宏）、
  dl/voicevox_onnxruntime*/lib/、dl/open_jtalk_dic_utf_8-1.11/，並已安裝 voicevox_core 0.16 與 numpy。需要 ffmpeg。
語音為 VOICEVOX:青山龍星、VOICEVOX:玄野武宏，發布時必須標示。"""
import glob, hashlib, io, json, os, subprocess, sys, wave
from concurrent.futures import ProcessPoolExecutor
import numpy as np

R = os.environ["VOICEVOX_DIR"]
# (聲線, 語速, 音高, 抑揚, 停頓倍率, 收尾拉長, 目標音量 dB)
TONE = {
    "00": (13, 1.17, 0.00, 1.15, 0.7, 1.0, -21.0),
    "01": (81, 1.22, 0.00, 1.20, 0.6, 1.3, -19.5),
    "02": (81, 1.20, 0.03, 1.40, 0.6, 1.6, -17.5),
    "03": (81, 1.18, 0.07, 1.55, 0.6, 1.9, -16.0),
    "10": (11, 1.17, 0.00, 1.10, 0.7, 1.0, -20.5),
}
FX = ("highpass=f=110,equalizer=f=250:t=q:w=1:g=-2,equalizer=f=3000:t=q:w=1:g=3,"
      "acompressor=threshold=-20dB:ratio=3:attack=4:release=90,alimiter=limit=0.95")
syn = None

def init():
    global syn
    from voicevox_core.blocking import Onnxruntime, OpenJtalk, Synthesizer, VoiceModelFile
    ort = Onnxruntime.load_once(filename=glob.glob(R + "/dl/voicevox_onnxruntime*/lib/libvoicevox_onnxruntime.so*")[0])
    syn = Synthesizer(ort, OpenJtalk(R + "/dl/open_jtalk_dic_utf_8-1.11"), cpu_num_threads=1)
    for k in (15, 4):
        with VoiceModelFile.open(R + "/vvm/%d.vvm" % k) as m:
            syn.load_voice_model(m)

def kana(cid):
    return cid, syn.create_audio_query(cid[3:], TONE[cid[:2]][0]).kana

def one(cid):
    style, speed, pitch, inton, pause, tail, level = TONE[cid[:2]]
    path = R + "/cache/" + hashlib.md5(repr((cid, TONE[cid[:2]], FX)).encode()).hexdigest()
    if not os.path.exists(path + ".ogg"):
        q = syn.create_audio_query(cid[3:], style)
        q.speed_scale, q.pitch_scale, q.intonation_scale = speed, pitch, inton
        q.pre_phoneme_length, q.post_phoneme_length = 0.01, 0.03
        for p in q.accent_phrases:
            m = p.pause_mora
            if isinstance(m, dict):       # voicevox_core 0.16 這一欄是 dict
                m["vowel_length"] *= pause
            elif m:
                m.vowel_length *= pause
        last = q.accent_phrases[-1].moras[-1]
        if cid[2] == "1":
            last.vowel_length *= tail
        elif cid.endswith(("！", "！　")):
            last.vowel_length *= 1.0 + (tail - 1.0) * 0.6
        w = wave.open(io.BytesIO(syn.synthesis(q, style)))
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float) / 32768
        loud = x[np.abs(x) > 0.01]
        x *= 10 ** (level / 20) / np.sqrt((loud ** 2).mean())
        x = np.tanh(x * 1.1) / 1.1
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(w.getframerate()), "-ac", "1", "-i", "-",
            "-af", FX, "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-serial_offset", "1", path + ".tmp.ogg"], input=x.astype("<f4").tobytes(), check=True)
        json.dump(len(x) / w.getframerate(), open(path + ".len", "w"))
        os.replace(path + ".tmp.ogg", path + ".ogg")
    return cid, open(path + ".ogg", "rb").read(), json.load(open(path + ".len"))

if __name__ == "__main__":
    ids = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    os.makedirs(R + "/cache", exist_ok=True)
    with ProcessPoolExecutor(os.cpu_count(), initializer=init) as ex:
        if "--kana" in sys.argv:
            seen = sorted({c[:2] + "0" + c[3:] for c in ids}, key=lambda c: c[3:])
            for c, k in ex.map(kana, {c[3:]: c for c in seen}.values(), chunksize=8):
                print(c[3:], "=", k.replace("'", "").replace("_", ""))
            sys.exit()
        idx, blob = {}, bytearray()
        for c, b, n in ex.map(one, ids, chunksize=8):
            idx[c] = [len(blob), len(b), round(n, 3)]
            blob += b
    os.makedirs(out, exist_ok=True)
    open(out + "/ja.pack", "wb").write(blob)
    json.dump(idx, open(out + "/ja.json", "w"), ensure_ascii=False, separators=(",", ":"))
    print(len(idx), "個片段", round(sum(v[2] for v in idx.values())), "秒", round(len(blob) / 1e6, 2), "MB")
