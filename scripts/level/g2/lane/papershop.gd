extends "res://scripts/level/g2/lane/lane.gd"
## 关门时人物与纸房都在铺内，门扇自然遮挡。推开后，幼魂仍守在纸房边。
const LATCH_X := 246.0
@onready var doors := $Art/Doors
@onready var push: Sprite2D = $Art/Push

func _ready() -> void:
	street_y = 437.0
	setup(Vector2(155, street_y))
	set_beat("closed")
	take_step(361, 403, -1.0)
	aim(896, 600)

func interact() -> void:
	if beat != "closed" or player.position.x < (LATCH_X - 28.0) * 2.0:
		return
	lock_pose(1)
	set_beat("approach")

func advance(dt: float) -> void:
	if beat == "approach":
		player.position.x = move_toward(player.position.x, LATCH_X * 2.0, 110 * dt)
		if not is_equal_approx(player.position.x, LATCH_X * 2.0):
			body.play("walk")
			return
		player.hide()
		push.show()
		hand.position = push.position + Vector2(-6, -23)
		hand.show()
		set_beat("open")
	if beat == "open":
		var reach := clampf(minf(elapsed, 1.03 - elapsed) / 0.39, 0.0, 1.0)
		push.frame = roundi(reach * 4.0)
		doors.set_open(smoothstep(0.39, 1.70, elapsed))
		if elapsed >= 1.03 and push.visible:
			end_call()
			push.hide()
			lock_pose(1)
		if elapsed >= 1.70:
			doors.z_index = -2
			$Stops/Closed.disabled = true
			player.set_physics_process(true)
			set_beat("wait")
	elif beat == "wait":
		take_step(361, 403, -1.0)
	else:
		accompany(dt)

func _process(_dt: float) -> void:
	aim(896.0 + smoothstep(380, 757, player.position.x * 0.5) * 256, 600)
	$Art/Night.position.x = -63 + (lens.position.x - 768) * 0.145

func destination() -> Vector2:
	# 先从石槛下到街面，再沿平地赶上提灯人。
	if child.position.y < street_y:
		var dx := clampf(meeting.x - call_start.x, -48, 48)
		return Vector2(call_start.x + dx, street_y)
	return meeting
