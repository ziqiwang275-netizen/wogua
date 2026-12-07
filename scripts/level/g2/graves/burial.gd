extends "res://scripts/level/g2/graves/pair.gd"
## 从左侧坟脚接入一条闭合小径。后半身被木标和坟土遮住时，仍能看见孩子的头。
const SHOP := "res://scenes/level/g2/lane/ch02_sc01_paper_shop.tscn"
const RIM := Vector2(440, 384)
const GROUND := 430.0
const FRONT := 4
const BACK := -2
var path := Curve2D.new()
var arc := 0.0
var exit_arc := 0.0
var caught_x := 0.0

func _ready() -> void:
	prepare_light()
	setup(Vector2(424, GROUND))
	lock_pose(-1)
	player.set_physics_process(true)
	take_step(453, GROUND, -1)
	for p in [RIM, Vector2(452,366), Vector2(500,351), Vector2(561,346),
			Vector2(610,341), Vector2(635,340), Vector2(695,351), Vector2(740,367),
			Vector2(754,386), Vector2(737,403), Vector2(667,417), Vector2(598,424),
			Vector2(518,419), Vector2(467,407), RIM]:
		path.add_point(p)
	set_beat("arrive")
	frame_road()

func attempt_call() -> void:
	if beat != "orbit":
		return
	# 退到近侧坟脚再跟灯。即使在木标正后方被叫住，也不会横穿坟身。
	var length := path.get_baked_length()
	exit_arc = 0.0 if arc < length * 0.5 else length
	call_name(1)
	set_beat("name")

func interact() -> void:
	if player.position.x > 220.0:
		return
	if beat == "follow":
		get_tree().change_scene_to_file(GRAVES[1])
	elif beat == "orbit":
		get_tree().change_scene_to_file(SHOP)

func on_path() -> void:
	var pos := path.sample_baked(arc)
	child.z_index = BACK if pos.y < 385.0 else FRONT
	take_step(pos.x, pos.y)

func turn(right: bool) -> void:
	wait_pose.hide()
	step.show()
	step.flip_h = right
	step.frame = 2 if elapsed < 0.20 else 3

func advance(dt: float) -> void:
	var x := player.position.x * 0.5
	var by_lamp := Vector2(x + GAP, GROUND)
	match beat:
		"arrive", "first", "follow":
			var cx := move_toward(child.position.x, by_lamp.x, dt * 106.0)
			take_step(cx, GROUND, -1)
			if beat == "arrive" and x <= 376:
				set_beat("notice")
			elif beat == "first" and (absf(x - caught_x) >= 45 or elapsed >= 2.0):
				set_beat("notice")
		"notice":
			turn(true)
			if elapsed >= 0.42:
				set_beat("back")
		"back":
			var pos := child.position.move_toward(RIM, dt * 99.0)
			take_step(pos.x, pos.y)
			if pos.is_equal_approx(RIM):
				arc = 0.0
				set_beat("orbit")
		"orbit":
			arc = fposmod(arc + dt * 105.0, path.get_baked_length())
			on_path()
		"name":
			# 先听见，再侧身。首次和再次都必须实走到灯边。
			if elapsed < 0.23 and child.z_index == BACK and child.position.x > 603 and child.position.x < 652:
				arc = move_toward(arc, exit_arc, dt * 124.0)
				on_path()
			if elapsed >= 0.23:
				turn(false)
				step.frame = 2 if elapsed < 0.49 else 3
			if elapsed >= CALL_SECONDS:
				end_call()
				set_beat("rim")
		"rim":
			arc = move_toward(arc, exit_arc, dt * 143.0)
			on_path()
			if is_equal_approx(arc, exit_arc):
				child.z_index = FRONT
				set_beat("return")
		"return":
			var pos := child.position.move_toward(by_lamp, dt * 122.0)
			take_step(pos.x, pos.y)
			if pos.is_equal_approx(by_lamp):
				caught_x = x
				player.set_physics_process(true)
				set_beat("first" if calls == 1 else "follow")

func frame_road() -> void:
	aim(768 + 310 * smoothstep(160, 445, player.position.x * 0.5), 582)
	$Art/Grass.position.x = -(lens.position.x - 768) * 0.09

func _process(_dt: float) -> void:
	frame_road()
