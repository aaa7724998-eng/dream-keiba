# 美術端

目前完成規格第 6 節的第 1、2 項：馬＋騎師、左右領先腳奔跑、五種步幅、踉蹌、跌倒、倒地、起身、騎師落馬、跳躍、出閘，規格第 3 節優先 A 的馬匹動作全部完成。第一個賽場（晴、陰、小雨、大雨）、閘門、觀眾與圍場完成。

實機跑分（Mali-G925 Immortalis，0.7 版）：18 匹、滿場 3 萬人，60 fps；動作晴 6.2、夜間 6.3、夜間大雨 7.0、雪 7.0 ms；大雨加 2 倍像素仍 60 fps。54 匹（0.4 版）50 fps、動作 15 ms。瓶頸在處理器，觀眾幾乎不佔處理器時間。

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

## 跑姿的個性與狀態

三個欄位疊加在奔跑上，可任意組合，著地蹄仍不滑。踉蹌、跳躍、出閘期間自動淡出。比較畫面：`demo/gaits.tscn`。

| 欄位 | 效果 |
|---|---|
| `knee_action` | 0 前蹄貼地掠過、0.5 標準、1 前臂抬平 |
| `effort` | 0.3 以下無變化，0.95 全開：身體壓低 5 cm、頭頸前送壓低、後軀收放加大、尾巴揚起 |
| `fatigue` | 0.15 起毛色因汗水變深發亮，0.55 起動作變化：點頭加重、後軀僵硬、後蹄拖低、身體左右搖晃、鞍邊起白沫。呼吸起伏隨之加大，停下後越累喘越快 |

`jockey = CELEBRATE`：騎師半起身，右手高舉鞭子。揮鞭與慶祝時韁繩交到左手。

## 踉蹌、跌倒、起身、落馬

切換 `gait` 就會播放，`refresh(delta)` 自動計時。對應 `RaceSim.State` 的建議用法：

| 模擬狀態 | 設定 | 時間 |
|---|---|---|
| `STUMBLE` | `gait = STUMBLE` | 兩個完整步，約 0.9 秒。從步伐相位 0 開始，所以最多晚一步啟動；期間照常推進 `stride_phase` |
| `DOWN` 0 到 1.8 秒 | 先設 `fall_kind`、`fall_side`，再設 `gait = FALL` | 前跌 1.8 秒、側跌 1.6 秒，約 1.2 秒時身體落定，與 14 m/s² 的減速吻合 |
| `DOWN` 1.8 到 5.2 秒 | `gait = DOWN` | 循環，會呼吸和抬頭 |
| `DOWN` 5.2 到 9 秒 | `gait = RISE` | 3.8 秒，最後回到站姿；播放時位置要固定 |
| `DOWN` 9 秒後往外移 | `gait = WALK` | |
| `LOOSE` | `jockey = UNSEATED`，馬維持 `GALLOP` | 騎師 1.5 秒內停住，4.4 秒時已坐起 |

- `fall_kind`：`FORWARD`（絆到前馬後蹄）或 `SIDE`（擦撞）。`fall_side`：-1 左、+1 右，騎師也往同側落馬。
- 進入 `FALL` 時騎師會自動落馬。落馬後騎師脫離馬匹，由美術端依當時的 `speed` 計算滑行；位置用 `jockey_position()` 取得，**後方馬匹閃避時請一併考慮**。騎師大約落在落馬點前方「速度 × 1 秒」處。
- `is_action_done()`：目前動作是否播完。
- **重播往回跳或換場時要呼叫 `reset()`**，騎師才會回到馬背。`action_time` 可直接指定跌倒、倒地、起身的秒數；騎師落馬目前只能從落馬當下開始播。

## 出閘

`gait` 新增 `START`（規格沒有這一項）。閘內用 `STAND`，反應時間到了切成 `START`；`is_action_done()` 後改 `GALLOP`。

動作由**離開閘門的距離**驅動，不是時間，所以任何加速度都不會滑步。涵蓋 19 m、五個漸長的步伐（1.6 m 到 6.0 m）。

```gdscript
h.start_distance = 已前進公尺數        # 不設定就由 speed 自動累計
h.stride_length = HorseVisual.start_stride(已前進公尺數, 這匹馬的步幅)
h.stride_phase = HorseVisual.start_phase(已前進公尺數)   # 19 m 以內；自己算相位時才需要
```

19 m 時相位剛好回到 0，之後照常以 speed / stride_length 推進。

## 跳過倒地的馬

動作佔三個完整步，第 1.45 步時馬身在障礙正上方。前後各 0.9 m 內蹄底離地至少 0.7 m，倒地的馬約 0.5 m 高。

`jump_over` 事件是在碰到時才發生，那時起跳已經太晚。比賽是先算完再播放，所以播放端要**提前看到事件**，從障礙前約 30 m 開始每格呼叫：

```gdscript
var q := HorseVisual.jump_approach(離障礙中心的公尺數, h.stride_phase, 原本步幅)
h.stride_length = q.stride_length      # 微調步幅，讓頂點剛好落在障礙上方
if q.jump: h.gait = HorseVisual.Gait.JUMP
```

切成 `JUMP` 後停止呼叫，步幅維持不變，`is_action_done()` 後改回 `GALLOP`。至少要有 22 m 助跑才能對準；只有 10 m 時最多會偏 2.2 m。

## 換掉佔位模型（race_3d.gd）

`RaceHorse` 的 `setup()`、`apply()` 與 `HorseRig` 相同，`CourseVisual` 取代 `TrackView` 與 `View3D.sky`。完整範例見 `art/demo/race_preview.gd`。

```gdscript
var course := CourseVisual.new(); world.add_child(course)
course.build(r.course, r.distance, rec.n)                       # rec.n 決定閘位數
course.set_weather(r.weather, 1.0, r.wetness, r.rail_wear)      # 第五個參數為漸變秒數

var h := RaceHorse.new(); world.add_child(h)
h.setup(r.entries[i], i + 1, rec.n)
h.bind(rec, i)                                                  # 出閘、提前起跳、倒轉重播都靠它
h.wetness = r.wetness                                           # 蹄後泥水量

# 每個畫面
h.transform = course.place(rem, lat, yaw)                       # 含坡度，取代 to_world + facing
h.apply(sample, t)                                              # 直接傳 t，不要加偏移
course.gate.set_race_time(t)                                    # 負值為關閘；25 秒後收起
course.update(dt * rate, camera, rem)                           # 比賽時間；rem 為鏡頭拍攝處
```

- **高度**：賽道有起伏。鏡頭和標籤的位置請用 `course.point(rem, lat, 離地高度)`。`slopes` 以外的路段平均分攤高度差，使一圈相接，例如翠原是 0.09% 的下坡。
- **步伐相位**：`bind()` 後由里程自行推進，不使用 `Sample.stride_phase`，否則出閘與低速會滑步。
- **換領先腳**：只在四腳騰空時換，因此比 `Sample.lead` 晚最多一步。
- **鏡頭**：`far` 建議 2600，否則看不到遠山。外欄外側 7 m 內沒有任何物件，樹至少離賽道 19 m。
- 大螢幕文字是名為 `Screen` 的 Label3D 子節點。
- 四個場地的路線、寬度、左右回與沙地顏色都正確，外觀各自不同；霧和強風只有光線與能見度。

## 賽前進場

`PreRace`（`course/pre_race.gd`）用同一批 `RaceHorse` 演出 44 秒：圍場繞行 10 秒 → 快步入場 7 秒 → 看台前慢跑 8 秒 → 最後 6 匹逐匹入閘 19 秒。結束時的位置與比賽 `t = 0` 相同，可直接接上。

```gdscript
var pre := PreRace.new(); add_child(pre); pre.setup(course, rec, horses)     # 換場時重新 setup
pre.apply(u, dt)              # u 從 0 到 PreRace.LENGTH；可任意跳轉或倒退。這段期間不要呼叫 RaceHorse.apply()
var c := pre.camera(u)        # 建議鏡頭 [位置, 注視點, 視角]，也可以自己拍
```

- 只想要其中一段：`PreRace.stage_at(u)` 回傳 [階段, 秒數]，`TIMES` 是各段長度。例如只播入閘：`u` 從 25 開始。
- 新步態：`TROT`（步幅 2.9 m，3 到 5 m/s，騎師隨步伐起坐）與 `CANTER`（4.6 m，5 到 9 m/s，左右領先腳）。這兩種與步行一樣步幅固定，`stride_length` 只影響奔跑；自己算相位時用 `HorseVisual.stride_of()`。
- 賽後收步時，`RaceHorse` 會自動由奔跑降到慢跑、快步、步行。
- `RaceHorse.stroll(步態, 已走公尺, 速度, dt)`：不靠比賽錄製也能移動馬匹。`gate.set_rear(閘位, 0 到 1)`：後門。

- 閘後繞圈時蹄子最多滑 15 cm，直走小於 1 cm；停進閘位收腿時會滑約 40 cm，被隔板擋住。閘門只在入閘段顯示，因為有些距離的閘門就在看台前。

## 賽後

`PostRace`（`course/post_race.gd`）演出 30 秒：冠軍在看台前慢跑揮手 9 秒 → 走向看台扶帽致意 9 秒 → 頒獎合照 12 秒。冠軍取自 `rec.finish_order[0]`，看板上的馬名、賽場、距離與時間都來自同一份錄製。

```gdscript
var post := PostRace.new(); add_child(post); post.setup(course, rec, horses)   # 換場時重新 setup
post.apply(u, dt)            # u 從 0 到 PostRace.LENGTH，可任意跳轉；這段期間不要呼叫 RaceHorse.apply()
var c := post.camera(u)      # [位置, 注視點, 視角]
post.finish()                # 離開時呼叫，其他馬會重新出現
```

- 新騎師姿勢：`jockey = WAVE`（揮手）與 `SALUTE`（扶帽再外揮）。只換右手臂，所有步態都能用，馬鞭會自動收起。
- 致意段停步收腿時蹄子會滑約 40 cm，建議鏡頭在那一刻切到騎師近景；自己拍的話請避開馬腳。
- 合照的觀眾布條與歡呼照舊由 `CrowdShow` 或 `set_mood(CHEER)` 控制。

## 圍場的個性與狀態

`PaddockManner.apply(visual, entry, crowd, clock, i, roam)`（`horse/paddock_manner.gd`）依 `RaceEntry` 的特性、`condition` 與觀眾密度設定下面的欄位，每個畫面在 `refresh()` 之前呼叫。完全由 `clock` 決定，可任意跳轉。`PreRace` 已經使用它，不必另外接。

| 馬 | 看得見的樣子 |
|---|---|
| 大舞台巨星 | 人越多越昂首，步伐輕快；小賽事沒有反應 |
| 怕吵 | 觀眾超過四成開始流汗、甩頭、側步，與 `race_sim.gd` 的扣體力門檻相同 |
| 當日狀態好 | 昂首、耳朵朝前 |
| 當日狀態差 | 垂頭、耳朵無力、很少張望 |

也可以自己設定 `HorseVisual`：

- `proud` 0 到 1：昂首步行。`sidle` -1 到 1：側步，馬身最多斜 21 度，前進方向仍是節點朝向；請平滑變化。兩者只在步行時有效，步幅同一般步行。
- `fidget = TOSS / SNORT`（1.6 秒、1.3 秒）：站立或步行時疊加。`fidget_time` 可指定秒數，負值會自動累計；同一動作要連播兩次時，請先設回 `NONE` 或自行指定秒數。
- `sweat` 0 到 1：緊張出汗，與疲勞分開。`RaceHorse.bind()` 會替怕吵的馬設定，比賽中也保留。
- 步行時著地蹄滑動：昂首小於 2 cm，側步小於 5 cm。

## 賽場的外觀

- 由 `course_scenery.gd` 依 `Course.name` 自動套用日本 11 場的外觀：東京、中山、京都、阪神、中京、新潟、福島、小倉、札幌、函館、大井。沒有列出的名稱使用東京的樣子。同一場的內外圈、草地與泥地共用場景，位置依實際路線計算。
- 地標依**真實方位角**擺放：`head` 是終點直線的羅盤方位（由國土地理院空拍圖量出），`at(方位角, 距離)` 取得世界位置，`far(u, f)` 是對面直線外 f 公尺處。遠山高度約放大 2 倍；富士山往終點直線方向挪近 11 度，直式畫面才入鏡。
- 各場特色：東京（富士山、高速公路、三角的大欅）、中山（雜木林、鐵路高架）、京都（內場大池、小島、天鵝、河堤與大河）、阪神（摺紙屋頂、甲山與六甲山、春天櫻花）、中京（內場紅色電車）、新潟（水田、水渠、雪山）、福島（吾妻連峰、信夫山、河川）、小倉（整片馬房、單軌電車、足立山）、札幌（白楊、紅藍屋頂馬房、手稻山）、函館（海、烏賊釣船、函館山、五角塔）、大井（運河、貨櫃起重機、單軌、都心夜景、燈飾）。
- `CourseScenery.month`（1 到 12，0 為不指定）要在 `CourseVisual.build()` **之前**設定，影響櫻花、紅葉與山頂積雪。
- **起跑延伸道**：先呼叫 `Course.start_from(距離)` 再 `build()`，地面、欄杆、缺口與閘門會自動建立；`turf_start` 內的距離，延伸道是草地。延伸道的高度由跑道緩緩接到場外地面。
- 草地賽的內側有泥地跑道；泥地賽的外側有 `TURF_BAND` 公尺寬的草地跑道，看台因此退後（`_sw` 是看台與場外的起算線）。大井只有泥地。
- 建立時 `_ring = true`，`point()`、`place()` 取環形跑道本身；建立後取比賽路線（含延伸道）。要在外部依整圈取點請用 `Course.loop()`。
- 看板、商標與文字都是自創的，不使用真實標誌。每座都支援全部天氣與日夜。列車、單軌、天鵝在場景樹內才會移動。


## 馬房與訓練短片

```gdscript
var s := StableScene.new(); add_child(s); s.build()      # 馬放原點、面向 +Z；自帶燈光與環境
s.set_hour(20.0)                                         # 白天、黃昏、夜間
horse.visual.bare = true                                 # 只留籠頭：沒有鞍、號碼布、騎師、韁繩
horse.visual.graze = 1.0                                 # 站立時低頭吃草，0 到 1，請平滑變化

var t := TrainingScene.new(); add_child(t)
t.setup(TrainingScene.Kind.HILL, [horse])                # HILL、PAIR（兩匹）、GATE、REST、BEND（過彎）、LONG（長距離）
t.apply(u, delta)                                        # u 為 0 到 LENGTH（4 秒），可任意跳
var c := t.camera(u); cam.global_transform = c[0]; cam.fov = c[1]
t.finish()                                               # 還原馬具與姿勢
```

兩者都自帶 `WorldEnvironment`，不要和賽場同時存在。提燈只照渲染第 2 層，馬只吃主光，避免卡通著色過曝。`RaceHorse.gallop()` 是不經比賽錄製的奔跑，可選擇從出閘動作開始。

## 拍賣會場（art/stable/auction_scene.gd）

```gdscript
var s := AuctionScene.new(); add_child(s); s.build("セレクトセール")      # 自帶燈光與環境，與 StableScene 只能有一個在場景樹裡
s.lot(horse, 3, "父 某某", "500 萬", 0.92)      # 牽馬員把馬牽進場；0.92 是 1 歲馬的體型
s.bid(who, "550 萬", "買家名字", big)            # who 是 Auction.RIVALS 的編號，-1 是玩家；舉牌、看板更新、切鏡頭
s.ask(次數)                                      # 0 到 2，次數越多燈光越暗，鑑定人舉槌
s.hammer(成交, who, "600 萬")                    # 落槌；玩家得標會有彩帶
s.update(dt); var c := s.camera()                # [Transform3D, 視角]，主角在畫面上半部，鏡頭不晃動
s.finish()                                       # 換回馬房前呼叫
```

- 買家的座位與長相在 `BUYERS`，順序同 `Auction.RIVALS`，多一位買家就要多一列；最後一列是玩家。
- 立體觀眾坐下時只是把身體往下沉（`SEAT`），腿要靠前面的桌子擋住。
- 測試：`test_race.gd -- auction`。

## 近看的細節

- 整體為二次元卡通渲染：兩段式明暗、暖色陰影、硬邊高光與描邊。描邊在 `jockey_outline`、`horse_outline`，由 `HorseVisual` 在鏡頭靠近時（視野約 18 m 內）才加上。角色的明暗自行計算，不吃環境光，日夜與陰雨都看得清楚。
- 馬：眼瞼、虹膜與瞳孔、鼻翼、嘴線、耳內、銜鐵環，鬃毛為一束束的髮束，毛皮有光澤帶。
- 騎師為原創造型：六頭多身的修長體型，立領、領巾、胸針、金邊、雙排釦、肩章、腰帶、外套下擺、反摺袖口與靴口。模型是一圈一圈規則佈線，關節處加圈，抬手彎膝不會起稜。
- 頭部比例（以眼睛高度的臉半寬為 1）：眼到下巴 1.3、眼中心離中線 0.58、虹膜寬 0.40、鼻子在眼到下巴的 1/3、嘴在 2/3。改臉時請維持這組比例，瀏海不要蓋住睫毛。
- 臉的起伏取自 `tools/face_relief.npz`：量測 VRoid Project 以 CC0 釋出的 Base_Female、Base_Male（https://opengameart.org/content/vroid-studio-cc0-models），男女平均後套到上述比例。量測方式見 `face_relief.py`。
- 技法參考米哈遊 Jack He 在 Unite Tokyo 2018 的公開演講：減弱臉部陰影、依視線偏移虹膜、條狀鋸齒的頭髮光環、可調粗細的背面描邊。只取技法與一般比例，造型與模型皆自製。
- 造型依據與比例量測見 [STYLE.md](STYLE.md)。
- 髮型由種子組合：瀏海四款；男生短髮、偶有束髮；女生及肩、鮑伯、馬尾、雙馬尾或辮子。要指定時在 `set_face()` 後呼叫 `set_hair(瀏海, 側後髮, 髮束)`。
- 過彎傾斜由 `RaceHorse.bank()` 依里程與速度計算，入彎前 38 m 開始漸漸傾斜、出彎後 38 m 內回正，馬頭微看彎內。綁定錄製（`bind()`）後不使用 `HorseMotion.Sample.lean`，因為它在彎道端點會分三階跳動。
- 頭髮、緞帶、領巾與外套下擺會隨速度、煞車、轉向與風飄動，`refresh()` 內自動計算，玩法端不用設定。風取自 `HorseVisual.air`（世界座標，公尺/秒），`CourseVisual` 與訓練場會依天氣設好；自製場景要風時自行指定。鏡頭遠時每 0.4 秒才更新一次。`refresh(0)` 會停住。
- 表情自動跟著比賽狀態：`effort` 高時壓眉、`fatigue` 高時張口喘氣冒汗、`smile` 時笑，平時會眨眼，玩法端不用另外設定。眼睛、眉毛與嘴由 `jockey.gdshader` 的 `face()` 畫出。勝負服的底色、副色、圖案與帽色仍由 `set_silks()` 決定。
- `RaceHorse.setup()` 會依馬名決定騎師長相。若要讓同一位騎師在不同馬上長相一致，請在 setup 後呼叫 `visual.set_face(hash(騎師名), 性別)`，性別 0 男、1 女、-1 由種子決定；`RaceEntry` 若有 `jockey` 物件且含 `name`，會自動使用該名字。
- `visual.goggles`：平時推到帽上露出臉，濕地或雪地比賽才戴上。`visual.smile` 為 0 到 1，勝利慶祝與賽後會張嘴笑。
- 臉、頸與頭髮不沾泥，臉也不接收投影。
- 臉的明暗取自 `horse/face_shade.png`（`tools/make_face_shade.py` 產生，改影形就改裡面的 `KEYS`）。頭部朝向由 `HorseVisual` 每幀傳入 `head_rot`：相容渲染器蒙皮後的切線有誤差，不能用來還原朝向。
- 泥漬由 `horse/mud.png`（`tools/make_mud.py` 產生）與 `horse/mud.gdshaderinc` 畫出，馬與騎師共用。`dirt` 是門檻：增加時泥塊一塊一塊冒出來。腿、胸前與腹部較多，騎師正面比背面多，小腿另有一層薄泥。
- 泥與蹄後揚土的顏色由 `RaceHorse` 依 `surface`（`bind()` 後取自賽場）、`wetness` 與 `snow` 自動設定。沒有 `bind()` 的馬要自己設 `surface`。不用 `RaceHorse` 時呼叫 `HorseVisual.set_mud()`。
- 蹄後揚起四種東西：土塊、草葉（草地）、塵團（乾燥的沙地最多）、水滴（濕地）。

## 跑分怎麼看

每列為：場景、平均／較差 5% fps、動＝馬匹動作、準＝固定計算量、繪＝繪製的 CPU 時間、GPU（手機支援才有），單位都是毫秒。頭尾兩列是同一個場景。「準」變大代表處理器降速，與畫面無關；「準」不變而某一場景變慢，才是那個場景太重。最後一列是螢幕更新率、省電模式與發熱狀態。

## 時段、風與霧

```gdscript
course.set_time(17.3)              # time_of_day，0 到 24。build() 依 Course.night 預設 20 點或 13 點
course.set_wind(setup.wind)        # 最後直線的順風（正）或逆風（負），m/s，與 RaceSetup.wind 相同
```

- 約 16 點起漸入黃昏，17 點多最美，19 點起為夜賽；清晨 5 到 8 點也是低斜的暖光。每個畫面都可以改時刻，光線連續變化。`time_name()` 回傳 清晨、白天、黃昏、夜間。`set_night()` 仍可使用。
- 黃昏的太陽低垂在最後直線前方，馬會迎著光跑，影子拉長；太陽一側的天空金橙、對側藍紫，雲越多越灰。任何天氣都能搭配。
- `set_weather()` 之後請再呼叫 `set_wind()`；沒有呼叫時依天氣吹固定方向的微風。旗桿、樹、應援布條、草浪、雨雪、霧團和落葉共用同一個風向（`course.wind`），玩家看旗子就知道順風或逆風。
- 旗桿在內場離內欄約 7 m：直線每 26 m 一支、對面直線每 65 m 一支。
- 強風的草浪與落葉在風速約 5 m/s 以上才明顯；沙地賽場吹起的是沙粒，雨雪天不出現。
- `Weather.FOG`：約 100 m 外只剩輪廓，貼地霧團會隨風飄。空拍與遠景鏡頭在霧天看不清楚，轉播請多用近景。

## 夜賽與雪

- `Course.night` 為真（大井）時，`build()` 自動換成夜間：照明塔、屋簷燈、星空、月亮，燈照不到的內場與遠山變暗。其他賽場可用 `course.set_night(true)`，隨時可切換，任何天氣都適用。霧雨雪會讓燈的光暈變大。
- 照明塔位置在 `course.lamp_spots`：外側離外欄 21 m（看台段沒有），內側離內欄 32 m。大螢幕與終點附近內側不設塔。
- `set_weather(Weather.SNOW, ...)` 會降雪並積雪。場外幾乎全白，賽道被踏過而露出草或沙，`wear` 越大內側露出越多；馬蹄揚起雪粉。`snow_amount()` 為積雪量。

## 觀眾與圍場

取代 `CrowdView` 只要換類別，`build()`、`update()`、`count` 用法相同；換掉後不要再建立 `CrowdView`，兩者位置重疊：

```gdscript
stands = CrowdShow.new(); world.add_child(stands)
stands.build(crowd, course, colors)          # 可加第四個參數 {馬: 副色}
stands.update(step, t)
```

`CrowdShow` 會依 `stand`、`fans`、`grade`、`mood(t)`、`excitement(t)` 設定下面這些功能，也可以自行呼叫。`build()` 後預設沒有觀眾。觀眾會看向 `course.update()` 傳入的 `rem` 位置。動作全在著色器裡，人數不影響處理器；翠原滿場約 3 萬人。

```gdscript
course.set_crowd(r.crowd, 圍場密度)          # 0 到 1；圍場省略時與看台相同
course.set_mood(CrowdVisual.Mood.CHEER)      # CALM 平靜 EXPECT 期待 TENSE 緊張 CHEER 歡呼 STUNNED 錯愕 GASP 驚呼
course.set_banners([{number = 7, name = "馬名", count = 9, a = h.silk_a, b = h.silk_b}])   # fan_banners；count 為手搖旗數
```

看台是真正的階梯與座椅，觀眾坐在椅子上，激動時站起來。圖卡 `crowd_a/b.png` 上半是站姿、下半是坐姿，各有放鬆、舉手、拍照、驚訝四種手勢；平靜時約兩成的人轉頭聊天。

- 路人共 12 種（青年、上班族、學生、中年、老先生老太太、男女童、高個、壯碩），各兩款髮型與配件，身高 0.9 到 1.97 m；服裝、髮色、膚色、眼鏡、鬍子再各自隨機。比例在 `CrowdVisual.SHARE`，造型在 `tools/build_crowd.py`（改完重跑，會一併重烘模型與遠景圖卡）。
- 欄邊與圍場前三排在 55 m 內用模型（每人約 850 面），其餘用圖卡（2 面）。圖卡由同一批模型烘出，切換時長相不變。
- 近看的人（牽馬人員、合照）用 `PeopleSet`，每人約 3,000 面並有描邊，可指定種類、款式、衣服顏色。
- 情緒約 0.5 秒內漸變，每個人反應時間不同。馬群經過時，附近的人會多起身、舉手、舉手機。
- 每匹有應援的馬掛兩幅布條（跑道欄邊與圍場），建議最多 9 匹。
- 下雨時欄邊和圍場的人會撐傘。人數不會自動減少，由 `r.crowd` 決定。

圍場在主看台後方，一圈 `PaddockVisual.LOOP` 約 118 公尺：

```gdscript
var p := course.paddock
h.visual.global_transform = p.place(u, 0.35)          # u 為沿步道的公尺，每秒加 1.45；第二個參數為離步道中心的距離
p.set_grooms([每匹馬的 u], 0.35, 累計步行公尺)         # 牽馬人員
p.set_leads(馬匹陣列)                                # 牽繩，馬匹 refresh() 之後呼叫；PreRace 已接好
p.set_board("第 11 場\n出走馬")
p.crowd.set_mood(...); p.crowd.update(dt, p.global_position)   # 只在鏡頭切到圍場時需要
```

跌倒的馬在 9 秒後會轉向外側步行離場，走到定點站住，不需要額外設定。

## 規格數字

| | 規格 | 目前 |
|---|---|---|
| 馬＋騎師近景 | 約 8,000 面 | 馬 8,050、騎師 11,600 到 12,900（18 m 內加描邊；依髮型而異） |
| 遠景 | 約 2,000 面 | 30 m 起約 9,700、100 m 約 7,400（匯入時自動減面） |
| 骨骼 | 約 50 | 馬 37、騎師 19（分開兩副骨架） |

著地蹄滑動：奔跑小於 4 cm，踉蹌與跳躍小於 7 cm，出閘小於 3 cm。跌倒與起身時，馬身穿地不超過 3 cm，尾巴不超過 6 cm。

## 重新產生

```sh
pip install bpy numpy scipy scikit-image
python3 art/tools/build_horse.py && python3 art/tools/build_jockey.py
art/tools/make_test_project.sh /tmp/arttest <godot-3d 的路徑>
godot --headless --path /tmp/arttest --import
godot --headless --path /tmp/arttest -s res://art/tools/test_slip.gd
godot --headless --path /tmp/arttest -s res://art/tools/test_actions.gd
godot --headless --path /tmp/arttest -s res://art/tools/test_jump_start.gd
# 以下需要完整專案（含 game/）
godot --headless --path . -s res://art/tools/test_race.gd -- course   # 或 slip、jump、leave、show
python3 art/tools/make_turf.py art/course/turf.png
```

模型為本專案自製。`horse/numbers.png` 沿用實驗版。

## 介面與轉播特效（`art/ui/`）

| 檔案 | 用途 |
|---|---|
| `ui_kit.gd` | 顏色、斜體字、斜切面板、枠色號碼。全遊戲共用，新畫面一律從這裡取色 |
| `race_form.gd` | 開賽前從 `RaceRecording` 算出每匹馬每 0.2 秒的勢頭（末腳全開、進逼、平穩、吃力、失速、受阻、落馬）與分割畫面的時機。只看當下的速度與體力，不看結果 |
| `race_hud.gd` | 轉播介面：賽事資訊、順位、馬群位置圖、馬頭上的號碼、字幕、人氣與結果面板。`setup()` 後每格呼叫 `update()` |
| `race_fx.gd` | 速度線、壓暗、直線的熱色光、閃光。只畫三角形，不讀畫面 |
| `cut_in.gd` | 分割畫面。用第 18 到 20 圖層隔開，只重畫指定的馬；主光要呼叫 `CutIn.light()` |
| `widgets.gd` | 馬房用的小圖形：數值環、能力雷達、賽事等級、賽道輪廓、名次大字 |

3D 的勢頭由 `RaceHorse.set_form(g, dt)` 顯示：g 為 1 時有火焰尾跡與橘色描邊，負值為冰藍描邊。
