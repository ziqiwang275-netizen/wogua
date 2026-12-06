extends "res://scripts/level/g1/gate/village_gate.gd"
## 1-6 回村只调用 G1 第二组的夜门与挂铃段。妹妹已进门，手中裂灯油尽，檐下不挂灯。
const Road = preload("res://scripts/level/g1/passage/road.gd")

func _ready() -> void:
	super()
	started = true
	arrival_time = 0.0
	sister.hide()
	$Carpentry/NightLamp.hide()
	$Fade/Curtain.show()

func _unhandled_input(event: InputEvent) -> void:
	Road.shortcut(event,get_tree(),2)

func _process(dt: float) -> void:
	clock += dt
	elapsed += dt
	var f := 76.0+elapsed*10.0
	marker = mini(176,floori(f+0.0001))
	_advance(f)
	_update_view(dt)
	sister.hide()
	$Carpentry/NightLamp.hide()
	$Carpentry/GroundGlow.visible = f<155.0
	$Fade/Curtain.modulate.a = 1.0-smoothstep(0.0,0.48,elapsed)
	$Fade/Curtain.visible = elapsed < 0.50
	if walking:
		player.set_physics_process(false)
		player.facing_dir = -1.0
		$Player/Visual.flip_h = true
		player.lamp.hide()
	$HandLamp.position = wood.to_global(Vector2(448,430)).lerp(player.position+Vector2(-13,-64),smoothstep(148.0,156.0,f))
	$HandLamp/Crack.frame = int(clock*2.0)%3
	var remaining := 1.0-smoothstep(156.0,171.0,f)
	$HandLamp/Crack.modulate.a = remaining
	$HandLamp.modulate = Color(0.35,0.47,0.60).lerp(Color.WHITE,remaining)
	if f >= 171.0 and player.lamp.oil>0:
		player.lamp.drain(player.lamp.oil)

