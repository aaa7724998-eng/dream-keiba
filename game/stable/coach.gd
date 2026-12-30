class_name Coach
## 新手提示：第一次遇到某個畫面時說明一次，按「知道了」後不再出現。內容依進度決定，不會擋住操作。

const TIPS := {
	"offers": ["歡迎來到你的馬房", "先挑一匹馬。便宜的馬現在比較弱，貴的馬潛力高。資金有限，留一些付每週開銷會比較安心。上方可以切換不同的馬。"],
	"home": ["每週做一件事", "一匹馬每週只能訓練、休息或出賽其中一樣，做完就過一週。先按「訓練」試試看。"],
	"train": ["怎麼選訓練", "每項訓練提升不同能力。按鈕上會寫練完後體力、心情、狀態的變化。出賽前的理想節奏是：強、中，最後一週練輕的，讓狀態到「絕佳」再上場。"],
	"tired": ["牠累了", "體力低的時候受傷機會高，比賽也跑不好。到「訓練」裡選休息，讓牠恢復一週。"],
	"race": ["可以出賽了", "體力和心情都不錯，試試看「出賽」。第一個目標是贏下一場未勝利賽。"],
	"card": ["挑一場比賽", "先找「對手較弱」或「實力接近」的比賽，再看距離適不適合。按「看看對手」不會花錢，也還沒正式報名。"],
	"prep": ["出賽前的準備", "上面是對手，往下可以選騎師和戰術。不確定就全部維持預設，直接按「出賽！」。比賽開始後不用操作，看牠跑就好。"],
	"report": ["看懂賽後報告", "輸了很正常。騎師會說哪裡吃虧，「下次建議」告訴你該改戰術還是加強訓練。"],
	"office": ["馬房能做什麼", "這裡可以買第二匹馬、升級設施，也可以看名馬榜。引退的好馬能留下來配種，生下新一代。"],
}

## 目前該顯示的提示，沒有就回傳空字串
static func pick(s: Stable, at: String) -> String:
	if s == null:
		return ""
	if at == "home" and s.taught.has("home") and s.horse:
		if s.horse.fatigue >= 45.0 and not s.taught.has("tired"):
			return "tired"
		if s.horse.record.is_empty() and (s.horse.age >= 3 or s.week >= RaceCalendar.DEBUT) and s.horse.fatigue < 35.0 and s.horse.hurt == 0 and not s.horse.done and not s.taught.has("race"):
			return "race"
	return at if TIPS.has(at) and not s.taught.has(at) else ""

## 已經玩過的存檔不需要教
static func skip_all(s: Stable) -> void:
	s.taught = TIPS.keys()
