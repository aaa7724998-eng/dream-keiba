class_name RaceRecording
extends RefCounted
## 整場比賽的錄製結果。畫面、導播、播報都只讀這份資料。

var setup: RaceSetup
var n := 0
var dt := 0.1
var frames := 0
## 每格資料依 frame * n + horse 排列
var s := PackedFloat32Array()        ## 前進距離
var lat := PackedFloat32Array()      ## 離內欄距離
var v := PackedFloat32Array()        ## 速度
var reserve := PackedFloat32Array()  ## 剩餘體力 0 到 1
var state := PackedByteArray()       ## RaceSim.State
var flags := PackedByteArray()       ## 1 被擋 2 衝刺 4 省力跟跑
var events: Array[Dictionary] = []   ## {t, type, a, b, sev, s, trait}
var order: Array[int] = []           ## 最終名次（含審議降級），不含未完賽
var finish_order: Array[int] = []    ## 實際衝線順序
var times := PackedFloat32Array()    ## 未完賽為 -1

func length() -> float:
	return (frames - 1) * dt

## 任意時間的內插值，arr 為上面任一浮點陣列
func sample(arr: PackedFloat32Array, i: int, t: float) -> float:
	var x := clampf(t / dt, 0.0, frames - 1.0)
	var k := mini(int(x), frames - 2)
	return lerpf(arr[k * n + i], arr[(k + 1) * n + i], x - k)

func state_at(i: int, t: float) -> int:
	return state[clampi(int(t / dt), 0, frames - 1) * n + i]

func flag_at(i: int, t: float) -> int:
	return flags[clampi(int(t / dt), 0, frames - 1) * n + i]

## 某時刻的順位（前到後）；已完賽的依名次固定
func ranking(t: float) -> Array:
	var o := range(n)
	var key := []
	for i in n:
		if times[i] >= 0.0 and t >= times[i]:
			key.append(1e6 - times[i])
		else:
			key.append(sample(s, i, t) - (1e5 if state_at(i, t) in [RaceSim.State.DOWN, RaceSim.State.LOOSE] else 0.0))
	o.sort_custom(func(a, b): return key[a] > key[b])
	return o
