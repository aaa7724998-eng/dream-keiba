#!/usr/bin/env python3
"""平行執行 batch_stats.gd 並彙整。用法：GODOT=路徑 tools/batch.py 場數"""
import json, os, subprocess, sys, tempfile
N = int(sys.argv[1]) if len(sys.argv) > 1 else 1000
base = int(sys.argv[2]) if len(sys.argv) > 2 else 1
P = os.cpu_count() or 1
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def merge(a, b):
    if isinstance(a, dict): return {k: merge(a[k], b[k]) if k in a and k in b else a.get(k, b.get(k)) for k in {**a, **b}}
    if isinstance(a, list): return [merge(x, y) for x, y in zip(a, b)]
    return a + b
with tempfile.TemporaryDirectory() as d:
    fs = [f"{d}/{i}.json" for i in range(P)]
    ps = [subprocess.Popen([os.environ.get("GODOT", "godot"), "--headless", "--path", root, "-s", "tools/batch_stats.gd", "--", str(N // P), str(base * 100 + i), f], stdout=subprocess.DEVNULL) for i, f in enumerate(fs)]
    if any([p.wait() for p in ps]): sys.exit("模擬失敗")
    r = None
    for f in fs:
        x = json.load(open(f)); r = x if r is None else merge(r, x)
C = r["count"]
print(f"{C:.0f} 場，每場 {r['ms']/C:.0f} ms，平均 {r['starters']/C:.1f} 頭")
print("能力排名勝率 1/2/3/4/其他:", " ".join(f"{x/C:.1%}" for x in r["rank"]))
print(f"首尾差 {r['spread']/C:.2f}s  冠亞差 {r['close']/C:.3f}s  領先易主 {r['leads']/C:.1f} 次")
print("\n事件        總數/場    幾場一次")
for k, v in sorted(r["events"].items(), key=lambda x: -x[1]): print(f"{k:14}{v/C:8.3f}{C/r['races'][k]:10.1f}")
idx = lambda z: f"{z[1]/z[2]:.2f} (n={z[0]:.0f})"
print("\n勝率指數（1.00 為平均）")
for k, v in sorted(r["style"].items()): print("  ", "逃先差追"[int(k)], idx(v))
for k, v in sorted(r["trait"].items(), key=lambda x: -x[1][1] / x[1][2]): print("  ", k, idx(v))
print()
for k, v in sorted(r["course"].items()):
    if k.startswith("T "): print("  ", k[2:], f"良馬場平均勝時 {v[1]/v[0]:.1f}s")
    else: print("  ", k, idx(v))
