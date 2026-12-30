# 播報員喊自取名：手機即時合成

`addons/name_voice` 是合成程式（純 C++，不依賴其他函式庫），`assets/voice/name.nv` 是聲音模型，
`assets/voice/name_dict.bin` 是讀音與重音的查詢表，`game/broadcast/name_call.gd` 把三者接起來。

重做步驟（路徑是試做時的工作資料夾，重跑前要改）：

1. `dict.py sys.dic 輸出.txt 輸出.bin`：把 NAIST 日語辭典濃縮成 1.2 MB 的表。`look.py` 是查表方法的對照版，`cmp.py` 拿它和完整辭典比較（555 個馬名重音 90% 相同）
2. `prep.py`：整理播報員的錄音（`../record.py` 產生）與文字標記。名字的重音以辭典為準，播報員唸法明顯不同時改用實際音高
3. `train.py 輸出資料夾 分鐘`：以 piper-plus zero-shot v1 的底模型接著練，`vits.py` 是自行重寫的模型結構，輸出與原模型一致。沒有顯示卡，4 核心每步約 1.4 秒
4. `gen.py`、`sim.py`：合成測試名字、量與播報員聲音的相似度
5. `export.py last.pt name.nv`：轉成手機用的檔案

編譯合成程式（在 `addons/name_voice/src`）：

```sh
F="-O3 -ffast-math -std=c++17 -shared -fPIC -fvisibility=hidden -Wall"
g++ $F -march=x86-64-v2 name_voice.cpp -o ../libname_voice.linux.x86_64.so
aarch64-linux-android24-clang++ $F -static-libstdc++ -Wl,-z,max-page-size=16384 -s name_voice.cpp -o ../libname_voice.android.arm64.so
```
