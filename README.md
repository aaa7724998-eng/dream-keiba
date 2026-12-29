# dream-keiba

3D 賽馬遊戲，玩家是馬主兼練馬師。Godot 4.5.1，Android 直向。

- [玩法企劃](docs/gameplay.md)
- [給美術端的介面規格](docs/art_interface.md)

## 目前進度：M1 比賽核心

用 Godot 4.5.1 開啟資料夾並執行，會看到俯視檢視器。點名單可以跟拍一匹馬，再點一次取消。

顏色代表跑法：紅＝逃、黃＝先、藍＝差、紫＝追。馬前方的紅線代表被擋住，後方的白線代表正在衝刺。

## 資料夾

| 路徑 | 內容 |
|---|---|
| `game/race/` | 比賽模擬。`race_setup` 輸入 → `race_sim` 計算 → `race_recording` 輸出 |
| `game/view/` | 俯視檢視器，只讀錄製結果 |
| `art/` | 美術端使用 |
| `tests/`、`tools/` | 測試與大量模擬統計 |

## 指令

```sh
godot --headless --path . --import                      # 第一次開啟前
godot --headless --path . -s tests/test_race.gd         # 測試
GODOT=/path/to/godot python3 tools/batch.py 1000        # 平衡與事故統計
```

字型 Noto Sans TC 採用 OFL 授權，見 `assets/NotoSansTC_OFL.txt`。
