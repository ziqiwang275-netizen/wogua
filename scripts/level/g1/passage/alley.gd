extends "res://scripts/level/g1/passage/road.gd"
## 走过正侧向穿门后进入墙根暗带。掉队由原 Soul 判定，试装允许停下审图。
var held_for_review := false
var dropped_x := 0.0

func _ready() -> void:
	start_at(Vector2(214,452),155.0,true)
	aim(768,618)
	sister.state_changed.connect(_state_changed)

func _state_changed(_before: int, state: int) -> void:
	if state == Soul.State.STRAGGLE:
		held_for_review = true
		dropped_x = sister.position.x
		sister.set_physics_process(false)
		beat = "wait"

func _physics_process(dt: float) -> void:
	age += dt
	var in_shade := player.position.x >= 1012.0 and sister.position.x < 1192.0
	sister.in_dark = in_shade
	sister.lead_scale = GameConfig.dark_lead_scale(player.lamp.oil) if in_shade else 1.0
	if held_for_review:
		# 只延长展示时间，两格掉队仍按原节奏曝光。回到真实牵引范围后交还控制。
		sister.t_lost = fmod(sister.t_lost+dt,2.0*Soul.STRAGGLE_FRAME_TIME)
		if sister.distance_to_lamp() <= sister.current_lead():
			held_for_review = false
			sister.t_lost = 0.0
			sister.set_physics_process(true)
	if not held_for_review:
		beat = "follow" if player.position.x < 590 else ("pass" if player.position.x<800 else "distance")

func _process(_dt: float) -> void:
	# 站定时魂在柱前可辨，穿门时前柱才从身前掠过。
	sister.z_index = 11 if held_for_review else 6
	var halo := $Sister/Visual/Halo as Polygon2D
	halo.scale = Vector2(1.7,0.9) if held_for_review else Vector2(1.1,0.96)
	halo.color = Color(0.73,0.84,0.8,0.20 if held_for_review else 0.13)
	$Sister/Visual/Core.self_modulate = Color(1.32,1.32,1.32) if held_for_review else Color.WHITE
	aim(player.position.x+44.0,618.0)
