"""打包安卓測試版。Godot 內建範本沒有宣告 TTS 服務，安卓 11 以後會找不到語音引擎，
所以匯出後補上 <queries>，再對齊、重新簽章。
用法：python3 tools/build_apk.py 輸出.apk
環境變數：GODOT、ANDROID_BUILD_TOOLS、GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD"""
import os, struct, subprocess, sys, tempfile, zipfile

ANDROID = "http://schemas.android.com/apk/res/android"
ACTION = "android.intent.action.TTS_SERVICE"

def add_queries(d):
    """在二進位 AndroidManifest 的 <application> 前插入 <queries><intent><action/></intent></queries>"""
    u = lambda f, o: struct.unpack_from("<" + f, d, o)
    _, ps = u("HHI", 8)[0], u("HHI", 8)[2]
    n, styles, flags, start, _ = u("5I", 16)
    assert styles == 0
    utf8 = bool(flags & 256); base = 8 + start; strs = []
    for i in range(n):
        o = base + u("I", 36 + 4 * i)[0]
        if utf8:
            o += 2 if d[o] & 128 else 1
            k = d[o]; o += 1
            if k & 128: k = (k & 127) << 8 | d[o]; o += 1
            strs.append(d[o:o + k].decode())
        else:
            k = u("H", o)[0]; o += 2
            if k & 0x8000: k = (k & 0x7FFF) << 16 | u("H", o)[0]; o += 2
            strs.append(d[o:o + 2 * k].decode("utf-16le"))
    if ACTION in strs:
        return d
    def sid(s, reuse=True):      # 新字串一律加在最後，不影響資源編號對應
        if reuse and s in strs: return strs.index(s)
        strs.append(s); return len(strs) - 1
    ns, name = sid(ANDROID), strs.index("name")
    q, it, ac, val = sid("queries"), sid("intent"), sid("action"), sid(ACTION)
    N = 0xFFFFFFFF
    beg = lambda s, at=b"": struct.pack("<HHIIIIIHHHHHH", 0x102, 16, 36 + len(at), 1, N, N, s, 20, 20, len(at) // 20, 0, 0, 0) + at
    end = lambda s: struct.pack("<HHIIIII", 0x103, 16, 24, 1, N, N, s)
    new = beg(q) + beg(it) + beg(ac, struct.pack("<IIIHBBI", ns, name, val, 8, 0, 3, val)) + end(ac) + end(it) + end(q)
    data = b""; off = []
    for s in strs:               # 重寫成 UTF-16 字串表
        off.append(len(data)); e = s.encode("utf-16le"); k = len(e) // 2
        data += (struct.pack("<H", k) if k < 0x8000 else struct.pack("<HH", 0x8000 | k >> 16, k & 0xFFFF)) + e + b"\0\0"
    data += b"\0" * (-len(data) % 4); head = 28 + 4 * len(strs)
    pool = struct.pack("<HHIIIIII", 1, 28, head + len(data), len(strs), 0, 0, head, 0) + struct.pack("<%dI" % len(off), *off) + data
    o = 8 + ps; app = strs.index("application")
    while not (u("H", o)[0] == 0x102 and u("I", o + 20)[0] == app): o += u("I", o + 4)[0]
    body = pool + d[8 + ps:o] + new + d[o:]
    return struct.pack("<HHI", 3, 8, 8 + len(body)) + body

def main(out):
    env = os.environ; bt = env["ANDROID_BUILD_TOOLS"]
    with tempfile.TemporaryDirectory() as t:
        raw, mid, al = (os.path.join(t, x) for x in ("raw.apk", "mid.apk", "al.apk"))
        subprocess.run([env.get("GODOT", "godot"), "--headless", "--path", ".", "--export-release", "Android", raw], check=True, stdout=subprocess.DEVNULL)
        with zipfile.ZipFile(raw) as a, zipfile.ZipFile(mid, "w") as b:
            for i in a.infolist():
                if i.filename.startswith("META-INF/") and i.filename.endswith((".SF", ".RSA", ".MF")): continue
                x = a.read(i); b.writestr(i, add_queries(x) if i.filename == "AndroidManifest.xml" else x, i.compress_type)
        subprocess.run([bt + "/zipalign", "-f", "-P", "16", "4", mid, al], check=True)
        subprocess.run([bt + "/apksigner", "sign", "--ks", env["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"], "--ks-key-alias", env["GODOT_ANDROID_KEYSTORE_RELEASE_USER"],
            "--ks-pass", "env:GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD", "--out", out, al], check=True, stderr=subprocess.DEVNULL)
    if os.path.exists(out + ".idsig"): os.remove(out + ".idsig")

if __name__ == "__main__":
    main(sys.argv[1])
