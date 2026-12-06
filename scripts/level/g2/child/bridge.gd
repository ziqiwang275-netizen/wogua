extends "res://scripts/level/g2/child/guide.gd"
## 桥背只认石板受力线。栏柱在路后，桥下的水面不参与角色高度。
const ROAD := [Vector2(230,337),Vector2(292,334),Vector2(342,329),Vector2(386,323),Vector2(433,318),Vector2(478,316),Vector2(532,318),Vector2(589,324),Vector2(640,330),Vector2(688,334),Vector2(726,337)]
const FAR_BANK := 734.0
const GAP := 29.0
var destination := 0.0

func _ready() -> void:
	setup(Vector2(258,ground(258)))
	aim(768,499)

func ground(x: float) -> float:
	if x <= ROAD[0].x: return ROAD[0].y
	for i in range(1,ROAD.size()):
		var next: Vector2 = ROAD[i]
		if x <= next.x:
			var prev: Vector2 = ROAD[i-1]
			return roundf(lerpf(prev.y,next.y,inverse_lerp(prev.x,next.x,x)))
	return ROAD[-1].y

func attempt_call() -> void:
	if beat!="wait" or player.position.x < FAR_BANK*2.0:return
	destination = player.position.x/2.0-GAP
	call_name(-1.0)
	set_beat("call")

func advance(dt: float) -> void:
	var x := player.position.x*0.5
	player.position.y = ground(x)*2.0
	var cx := child.position.x
	if beat=="call" and elapsed>=CALL_SECONDS:
		end_call()
		set_beat("cross")
	if beat=="cross":
		cx = move_toward(cx,destination,dt*108.0)
		if is_equal_approx(cx,destination):
			set_beat("met")
			player.set_physics_process(true)
	elif beat=="met":
		# 进入 60 W 内后恢复陪走，先过桥的动作不会反复触发。
		if absf(x-cx)>GAP:
			cx = move_toward(cx,x-signf(x-cx)*GAP,dt*102.0)
	take_step(cx,ground(cx),signf(x-cx),beat=="call" and elapsed>0.50)

func _process(_dt: float) -> void:
	# 让两岸在回身时都留在画内。
	aim(768.0+smoothstep(490,786,player.position.x*0.5)*238.0,499)
