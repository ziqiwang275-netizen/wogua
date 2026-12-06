extends "res://scripts/level/g1/passage/road.gd"
## 远路和白门是两个 960×540 分层景片，沿同一地线横向铺接。
const OFFSET := 840.0
const HOME := "res://scenes/level/g1/passage/home_bell.tscn"
const EDGE := Vector2(652,384)
const STOP := 444.0
var elapsed := -1.0
var soul_start := Vector2.ZERO
var stopped_at := 0.0
var turned := false
var changing := false
@onready var pool: Sprite2D = $Art/Pool
@onready var glance: Sprite2D = $Art/Threshold/LookBack
@onready var curtain: ColorRect = $Fade/Curtain

func _ready() -> void:
	start_at(Vector2(208,452),152)
	$Stops/Right.position.x = (OFFSET+STOP)*2.0+42.0
	aim(768,618,3600.0)
	_set_light()

func _physics_process(dt: float) -> void:
	age += dt
	var x := player.position.x*0.5
	if elapsed < 0.0:
		player.position.y = 2.0*lerpf(452.0,477.0,smoothstep(760.0,1080.0,x))
		follow_soul(dt,player.position.x-108.0,player.position.y)
		beat = "far" if x<800 else ("shade" if x<1110 else "near")
		if x >= OFFSET+STOP-0.01:
			elapsed = 0.0
			stopped_at = player.position.x
			soul_start = sister.position + spirit.position
			player.set_physics_process(false)
			player.velocity = Vector2.ZERO
			body.play("idle")
			beat = "stop"
		return
	elapsed += dt
	# 人止于投影外。妹妹独自穿过门光，门沿回望后隐入白色。
	var goal := (EDGE+Vector2(OFFSET,0))*2.0
	var u := smoothstep(0.48,2.74,elapsed)
	var flight := soul_start.lerp(goal,u)
	flight.y -= sin(PI*u)*22.0
	sister.position = flight
	spirit.position = Vector2.ZERO
	sister.visible = elapsed < 2.74
	glance.visible = elapsed >= 2.74 and elapsed < 4.6
	glance.position = Vector2(642,352) + Vector2(21,-16)*smoothstep(3.82,4.60,elapsed)
	glance.modulate.a = 1.0-smoothstep(3.82,4.60,elapsed)
	if elapsed>=0.48:beat = "cross"
	if elapsed>=2.74:beat = "look"
	if elapsed>=4.60:beat = "alone"
	if elapsed >= 5.15:
		if not turned:
			turned = true
			player.facing_dir = -1.0
			player.lamp.set_facing(-1.0)
			player.lamp.position.x = -absf(player.lamp.position.x)
			body.flip_h = true
			body.play("walk")
		beat = "return"
		player.position.x = stopped_at-GameConfig.V_WALK*(elapsed-5.15)
		curtain.visible = true
		curtain.modulate.a = smoothstep(6.42,7.10,elapsed)
		if elapsed >= 7.22 and not changing:
			changing = true
			get_tree().change_scene_to_file.call_deferred(HOME)

func _set_light() -> void:
	var x := player.position.x*0.5
	var fade := smoothstep(725.0,1100.0,x)
	player.lamp.set_light_fade(fade)
	$Player/Lamp/Body/Flame.modulate.a = 1.0-fade
	pool.visible = fade<1.0
	pool.position = Vector2(x-132.0,player.position.y*0.5-114.0)
	pool.modulate.a = (1.0-fade)*0.79

func _process(_dt: float) -> void:
	_set_light()
	var x := player.position.x*0.5
	aim(player.position.x+lerpf(52.0,228.0,smoothstep(790.0,1200.0,x)),lerpf(618.0,590.0,smoothstep(875.0,1190.0,x)),3600.0)

