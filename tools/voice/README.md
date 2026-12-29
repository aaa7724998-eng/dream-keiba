# 日語播報錄音

`ref/` 是聲音的來源：`caster_0` 到 `caster_3` 是播報員四級語氣（平靜、熱絡、激昂、嘶吼），`analyst` 是解說員。
只要沿用這些檔案，之後新增的馬名或台詞聽起來就是同一個人。

```sh
W=/tmp/voice    # 工作資料夾，保留它就只需要錄新增的片段
godot --headless --path . -s res://tools/voice/list.gd -- $W/list.json
QWEN_TTS=模型資料夾 python tools/voice/record.py $W/list.json $W 0      # 約一小時（4 核心，無顯示卡）
python tools/voice/judge.py $W/list.json $W                             # 檢查，列出待重錄
QWEN_TTS=模型資料夾 python tools/voice/record.py $W/list.json $W 1      # 重錄不合格的，再跑一次 judge，直到剩下的可以接受
python tools/voice/judge.py $W/list.json $W --pack assets/voice
godot --headless --path . -s tests/test_voice.gd
```

record.py 需要 `qwen-tts`；judge.py 需要 `faster-whisper`、`pyopenjtalk-plus`、`ffmpeg`。兩者的套件版本會衝突，請分開安裝。
