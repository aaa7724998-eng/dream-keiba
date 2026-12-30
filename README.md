# dream-keiba

3D 賽馬遊戲，玩家是馬主兼練馬師。Godot 4.5.1，Android 直向。

- [玩法企劃](docs/gameplay.md)
- [給美術端的介面規格](docs/art_interface.md)

## 目前進度

- **M1 比賽核心**：完成。一萬場統計：跌倒約 185 場一次、連環撞倒約 1000 場一次、踉蹌約 24 場一次。
- **M2 跑姿與特性外觀**：第一版完成，已接上美術端的馬、騎師與賽場。
- **M3 轉播**：第一版完成。自動導播與慢動作重播、播報與解說（日語配音四級語氣，中文字幕）、人氣賠率、依賽事大小變化的觀眾、現場音效。賽前進場、賽後頒獎、四座賽場、時段與天氣使用美術端的成果；現場音效使用 CC0 真實錄音。
- **M4 養馬**：完成。訓練、選賽事、騎師與賽前戰術、賽後報告、存檔；馬房與訓練畫面已接上美術。
- **1.0**：完成。配樂、新手提示、存檔備份碼、設定、順暢度保險。只供個人手機遊玩，不上架。
- **M5 內容**：完成。多匹馬、配種、設施、三冠與年度代表馬、宿敵、馬券。
- **1.1**：賽場與賽程換成日本真實的 11 座賽場、26 條跑道、140 場重賞；轉播介面、馬房介面與各賽場景色全面更新。
- **1.5**：種馬系統、120 幀。
- **1.4**：拍賣會。
- **1.3**：少見的跑法「大逃」、訓練重新設計、從 2 歲開始養。
- **1.2**：39 匹傳說名馬、現役馬名鑑、穩定的轉播鏡頭。

用 Godot 4.5.1 開啟並執行即可開始經營馬房；標題畫面的「自由觀賽」可任意看比賽。自由觀賽時點上方號碼可跟拍一匹馬。

## 資料夾

| 路徑 | 內容 |
|---|---|
| `game/race/` | 比賽模擬。`race_setup` 輸入 → `race_sim` 計算 → `race_recording` 輸出 |
| `game/race/horse_motion.gd` | 由錄製結果推算步幅、領先腳、頭頸、耳朵等動作參數 |
| `game/stable/` | 養馬。規則在 `stable`、`horse`、`training`、`calendar`、`jockeys`、`race_report`，畫面在 `stable_ui` |
| `game/view3d/` | 比賽轉播畫面、順暢度保險 |
| `game/broadcast/` | 轉播：導播排鏡頭、取景、播報、語音、觀眾、聲音 |
| `assets/sfx/`、`assets/music/` | 音效與配樂，來源見各自的 `CREDITS.md`（全部 CC0 或自製） |
| `art/` | 美術端使用 |
| `tests/`、`tools/` | 測試與大量模擬統計 |

## 指令

```sh
godot --headless --path . --import                      # 第一次開啟前
godot --headless --path . -s tests/test_race.gd         # 比賽測試
godot --headless --path . -s tests/test_motion.gd       # 跑姿測試
godot --headless --path . -s tests/test_art_link.gd     # 比賽資料與美術銜接測試
godot --headless --path . -s tests/test_broadcast.gd    # 導播、播報、觀眾測試
godot --headless --path . -s tests/test_show.gd         # 從頭到尾播完一場
godot --headless --path . -s tests/test_name_call.gd    # 自取名的讀音與合成
godot --headless --path . -s tests/test_voice.gd        # 日語錄音與台詞本一致
godot --headless --path . -s tests/test_stable.gd       # 電腦玩家玩多年，檢查存檔與難度
godot --headless --path . -s tests/test_career.gd       # 從標題按到賽後報告的完整流程
GODOT=/path/to/godot python3 tools/batch.py 1000        # 平衡與事故統計
```

日語播報以 [Qwen3-TTS](https://huggingface.co/Qwen/Qwen3-TTS-12Hz-0.6B-Base)（Apache-2.0）產生，聲音為自行設計，不是真人。
台詞在 `game/broadcast/talk_book.gd`，改了日文或馬名後照 [tools/voice/README.md](tools/voice/README.md) 重錄。
自取的馬名在手機上即時合成，做法見 [tools/voice/name/README.md](tools/voice/name/README.md)，使用的模型與辭典授權見 `assets/voice/CREDITS.md`。

字型 Noto Sans TC 採用 OFL 授權，見 `assets/NotoSansTC_OFL.txt`。
