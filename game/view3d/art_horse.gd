class_name ArtHorse
extends Node3D
## 把 HorseMotion.Sample 轉給美術端的 HorseVisual。介面與佔位的 HorseRig 相同。

const FALL_END: Array[float] = [1.8, 1.6]
const RISE_AT := 5.2
const COATS := [[Color(.36, .175, .085), Color(.035, .026, .022), Color(.035, .027, .024), 1.0],
	[Color(.17, .088, .052), Color(.025, .02, .018), Color(.024, .02, .018), 1.0],
	[Color(.50, .235, .095), Color(.33, .15, .065), Color(.52, .28, .13), 0.0],
	[Color(.075, .052, .043), Color(.02, .017, .016), Color(.02, .017, .016), 1.0],
	[Color(.60, .60, .60), Color(.20, .20, .21), Color(.42, .42, .43), 1.0]]

var vis: HorseVisual
var jockey: Node3D
var near := true
var _last := -1.0

func setup(e: RaceEntry, num: int, field := 18) -> void:
	vis = HorseVisual.new()
	add_child(vis)
	jockey = vis._jockey_root
	var r := RandomNumberGenerator.new()
	r.seed = hash([e.name, e.speed, "look"])
	var c: Array = COATS[[0, 0, 0, 0, 1, 1, 2, 2, 3, 4][r.randi() % 10]]
	vis.set_horse_look(c[0], c[1], c[2], c[3], r.randi() % 16 if r.randf() < 0.5 else 0, r.randi() % 4)
	var cap: Color = HorseRig.CAPS[clampi((num - 1) * 8 / maxi(field, 8), 0, 7)]
	vis.set_silks(num, Color(.93, .93, .93), Color.from_hsv(r.randf(), .85, .75), Color.from_hsv(r.randf(), .7, .9) if r.randf() < .6 else Color.WHITE, cap, r.randi() % 7, r.randf() < .5)

func apply(m: HorseMotion.Sample, time: float) -> void:
	var dt := time - _last
	var jumped := _last < 0.0 or dt < 0.0 or dt > 1.0
	_last = time
	vis.speed = m.speed
	vis.stride_length = m.stride_length
	vis.stride_phase = m.stride_phase
	vis.lead = HorseVisual.Lead.LEFT if m.lead > 0.0 else HorseVisual.Lead.RIGHT
	vis.lean = -m.lean            # 美術端以右為正
	vis.look = -m.head_turn
	vis.head_height = m.head_height
	vis.ears = m.ears
	vis.dirt = m.dirt
	vis.knee_action = m.knee_action
	vis.effort = m.effort
	vis.fatigue = m.fatigue
	vis.start_distance = m.distance
	vis.action_time = -1.0
	match m.gait:
		HorseMotion.Gait.STAND: vis.gait = HorseVisual.Gait.STAND
		HorseMotion.Gait.WALK: vis.gait = HorseVisual.Gait.WALK
		HorseMotion.Gait.CANTER: vis.gait = HorseVisual.Gait.CANTER
		HorseMotion.Gait.STUMBLE: vis.gait = HorseVisual.Gait.STUMBLE
		HorseMotion.Gait.JUMP: vis.gait = HorseVisual.Gait.JUMP
		HorseMotion.Gait.START: vis.gait = HorseVisual.Gait.START
		HorseMotion.Gait.FALL: _fall(m)
		_: vis.gait = HorseVisual.Gait.GALLOP
	match m.jockey:
		HorseMotion.Jockey.PUSH: vis.jockey = HorseVisual.Jockey.PUSH
		HorseMotion.Jockey.WHIP: vis.jockey = HorseVisual.Jockey.WHIP
		HorseMotion.Jockey.PULL: vis.jockey = HorseVisual.Jockey.RESTRAIN
		HorseMotion.Jockey.OFF: vis.jockey = HorseVisual.Jockey.UNSEATED
		HorseMotion.Jockey.CELEBRATE: vis.jockey = HorseVisual.Jockey.CELEBRATE
		_: vis.jockey = HorseVisual.Jockey.CRUISE
	if jumped:
		vis.reset()
		dt = 0.0
	vis.refresh(dt)

func _fall(m: HorseMotion.Sample) -> void:
	vis.fall_kind = HorseVisual.Fall.FORWARD if m.fall_side == 0 else HorseVisual.Fall.SIDE
	vis.fall_side = m.fall_side if m.fall_side != 0 else -1
	var g := m.gait_time
	var end := FALL_END[vis.fall_kind]
	if g < end:
		vis.gait = HorseVisual.Gait.FALL
		vis.action_time = g
	elif g < RISE_AT:
		vis.gait = HorseVisual.Gait.DOWN
		vis.action_time = g - end
	elif g < 9.0:
		vis.gait = HorseVisual.Gait.RISE
		vis.action_time = g - RISE_AT
	else:
		vis.gait = HorseVisual.Gait.WALK
		vis.stride_phase = fposmod(g / 1.4, 1.0)
