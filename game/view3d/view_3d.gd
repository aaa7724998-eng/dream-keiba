class_name View3D
extends RefCounted
## 佔位場景的共用設定

static func sky(root: Node3D, night := false, gloom := 0.0) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0b1024") if night else Color("8fc1ea").lerp(Color("8d979f"), gloom)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("9fb2d8") if night else Color("dfe9f5")
	e.ambient_light_energy = 0.45 if night else 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 55, 0)
	sun.light_energy = 0.7 if night else lerpf(1.0, 0.35, gloom)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	root.add_child(sun)
