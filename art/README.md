# 美術端

目前完成規格第 6 節的第 1 項：馬＋騎師、左右領先腳奔跑、滑步驗證、手機跑分場景。

| 路徑 | 內容 |
|---|---|
| `horse/horse_visual.gd` | 玩法端唯一需要使用的類別 `HorseVisual` |
| `horse/horse.glb`、`jockey.glb` | 模型與動作，由 `tools/` 產生，不要手改 |
| `demo/bench.tscn` | 驗收與跑分場景 |
| `tools/` | 產生模型與動作的 Python、滑步測試 |

## 玩法端怎麼用

```gdscript
var h := HorseVisual.new()
add_child(h)
h.set_horse_look(毛色, 末端色, 鬃毛色, 末端變深0到1, 白襪位元, 臉部白斑)
h.set_silks(馬號, 號碼布色, 主色, 副色, 帽色, 花樣0到6)

# 每個畫面
h.position = ...            # 地面上的點
h.rotation.y = heading      # 0 = 朝 +Z
h.gait = HorseVisual.Gait.GALLOP
h.stride_length = 7.1
h.stride_phase = ...        # 每秒前進 speed / stride_length
h.refresh(delta)
```

欄位名稱同規格第 4 節。規格沒寫明、這裡先定下的約定：

- **`stride_phase` 的 0**：非領先側的後腿著地。左右領先腳互為鏡像，相位對齊，任何時候都能換腳。
- **`lean`**：-1 向左、+1 向右，最大約 17 度。
- **`look`**：規格之外新增，頭左右轉，-1 向左、+1 向右。
- 只有 `speed` 時，可先呼叫 `advance_phase(delta)` 推進相位。

著地順序（以左領先為例，相位）：

| | 右後 | 左後 | 右前 | 左前 |
|---|---|---|---|---|
| 奔跑，左領先 | 0 | 0.12 | 0.33 | 0.505 |
| 步行，步幅 1.75 m | 0 | 0.50 | 0.25 | 0.75 |

右領先時左右對調，所以左前腳在相位 0.33 著地。奔跑片段的步幅為 6.0、6.5、7.1、7.6、8.0 m，中間值自動混合。

## 尚未支援

- `gait`：快步暫時顯示為步行；慢跑、踉蹌、跌倒、倒地、起身、跳躍暫時顯示為奔跑。
- `jockey`：落馬、慶祝暫時顯示為巡航。
- `knee_action`、`effort`、`fatigue`：收得到，但沒有效果。

## 規格數字

| | 規格 | 目前 |
|---|---|---|
| 馬＋騎師近景 | 約 8,000 面 | 約 8,650 面 |
| 遠景 | 約 2,000 面 | 50 m 約 3,700、100 m 約 3,200（匯入時自動減面） |
| 骨骼 | 約 50 | 馬 37、騎師 19（分開兩副骨架） |

著地蹄滑動在步幅 6.0 到 8.0 m 之間都小於 4 cm（蹄離地 1.2 cm 以內都算著地）。

## 重新產生

```sh
pip install bpy numpy scipy scikit-image
python3 art/tools/build_horse.py && python3 art/tools/build_jockey.py
art/tools/make_test_project.sh /tmp/arttest <godot-3d 的路徑>
godot --headless --path /tmp/arttest --import
godot --headless --path /tmp/arttest -s res://art/tools/test_slip.gd
```

模型為本專案自製。`horse/numbers.png` 沿用實驗版。
