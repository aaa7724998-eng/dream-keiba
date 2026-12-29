# dream-keiba

3D 賽馬遊戲，玩家是馬主兼練馬師。Godot 4.5.1，Android 直向。

- [玩法企劃](docs/gameplay.md)
- [給美術端的介面規格](docs/art_interface.md)

## 目前進度

- **M1 比賽核心**：完成。一萬場統計：跌倒約 185 場一次、連環撞倒約 1000 場一次、踉蹌約 24 場一次。
- **M2 跑姿與特性外觀**：第一版完成，已接上美術端的馬、騎師與賽場。

用 Godot 4.5.1 開啟並執行即可看立體比賽。點上方號碼可跟拍一匹馬，「跑姿比較」可並排檢查步態。
俯視除錯工具在 `game/view/race_viewer.tscn`。

## 資料夾

| 路徑 | 內容 |
|---|---|
| `game/race/` | 比賽模擬。`race_setup` 輸入 → `race_sim` 計算 → `race_recording` 輸出 |
| `game/race/horse_motion.gd` | 由錄製結果推算步幅、領先腳、頭頸、耳朵等動作參數 |
| `game/view3d/` | 立體檢視：步態產生、馬匹與騎師、佔位賽道、跑姿比較 |
| `game/view/` | 俯視除錯工具，只讀錄製結果 |
| `game/placeholder/` | 佔位素材，馬匹模型為 Quaternius（CC0） |
| `art/` | 美術端使用 |
| `tests/`、`tools/` | 測試與大量模擬統計 |

## 指令

```sh
godot --headless --path . --import                      # 第一次開啟前
godot --headless --path . -s tests/test_race.gd         # 比賽測試
godot --headless --path . -s tests/test_motion.gd       # 跑姿測試
godot --headless --path . -s tests/test_art_link.gd     # 比賽資料與美術銜接測試
GODOT=/path/to/godot python3 tools/batch.py 1000        # 平衡與事故統計
```

字型 Noto Sans TC 採用 OFL 授權，見 `assets/NotoSansTC_OFL.txt`。
