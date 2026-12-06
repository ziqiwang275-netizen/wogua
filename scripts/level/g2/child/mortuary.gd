extends "res://scripts/level/g2/child/guide.gd"
## 怕黑。先走到堂内，再亮手灯、亮地面、亮棺沿，目送幼魂过槛。
const INSIDE := 440.0
const IGNITE := 0.48
const APPROACH := 1.65
var range_a := 0.0
var light_at := -1.0
var crossed_at := -1.0
@onready var path: Sprite2D = $Art/Path
@onready var light_mat: ShaderMaterial = path.material
@onready var raise: Sprite2D = $Art/Raise

func _ready() -> void:
	setup(Vector2(294,454))
	lit = false
	player.lamp.set_light_fade(1.0)
	$Player/Lamp/Body/Flame.hide()
	$Player/Lamp/Body/Shell.modulate = Color(0.49,0.57,0.69)
	aim(768,630)

func interact() -> void:
	if beat!="wait" or player.position.x<INSIDE*2.0:return
	lock_pose(-1.0)
	set_beat("raise")
	raise.position = player.position*0.5
	var high := raise.position+Vector2(-34.5,-62)
	hand.position = high
	hand.show()
	$Art/Hand/Dark.show()
	$Art/Hand/Dark.modulate = Color(0.40,0.53,0.68)
	$Art/Hand/Lamp.hide()
	$Art/Hand/Glow.hide()
	player.hide()
	raise.show()
	light_mat.set_shader_parameter("source",high-path.position)

func advance(dt: float) -> void:
	var x := player.position.x*0.5
	var cx := child.position.x
	if beat=="raise" and elapsed>=IGNITE:
		lit = true
		light_at = age
		$Art/Hand/Dark.hide()
		$Art/Hand/Lamp.show()
		$Art/Hand/Glow.show()
		path.show()
		set_beat("light")
	if lit:
		range_a = smoothstep(0.0,1.05,age-light_at)
		light_mat.set_shader_parameter("reach",range_a)
		if age-light_at>0.44:
			$Art/Coffin.frame = 1
			$Art/Lid.frame = 1
		if beat=="light" and age-light_at>=APPROACH:
			set_beat("enter")
	if beat=="enter":
		# 跨过石槛的两步收短，进门后跟上提灯人。
		var pace := 42.0 if cx<278 else 68.0
		cx = move_toward(cx,x-72.0,dt*pace)
		if crossed_at<0.0 and cx>=257.0:crossed_at=age
		if is_equal_approx(cx,x-72.0):
			set_beat("inside")
	elif beat=="inside" and elapsed>1.55:
		hand.hide()
		raise.hide()
		$Player/Lamp/Body/Flame.show()
		$Player/Lamp/Body/Shell.modulate = Color.WHITE
		player.lamp.set_light_fade(0.0)
		player.show()
		$Stops/Inside.set_deferred("disabled",true)
		player.set_physics_process(true)
		set_beat("follow")
	elif beat=="follow":
		if absf(x-cx)>65.0:
			cx = move_toward(cx,x-signf(x-cx)*65.0,dt*94)
	var y := 467.0-13.0*smoothstep(218,239,cx)
	take_step(cx,y,1.0,beat=="light" and elapsed>1.02)

func _process(_dt: float) -> void:
	aim(768.0+smoothstep(294,506,player.position.x*0.5)*249.0+maxf(0,player.position.x-1030),630.0)
