extends "res://scripts/level/g2/child/guide.gd"
## 两条街共享 G2 提灯人、叫名冷却和灯的挂点。世界单位 W = 原画单位 A × 2。
const STREETS := [
	"res://scenes/level/g2/lane/ch02_sc01_paper_shop.tscn",
	"res://scenes/level/g2/lane/ch02_sc02_alley_children.tscn",
]
const GAP := 29.0
var call_start := Vector2.ZERO
var meeting := Vector2.ZERO
var street_y := 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1, KEY_2]:
		get_tree().change_scene_to_file(STREETS[event.keycode - KEY_1])
	elif not (event is InputEventKey and event.keycode == KEY_3):
		super._unhandled_input(event)

func attempt_call() -> void:
	if beat != "wait":
		return
	var dx := player.position.x / 2.0 - child.position.x
	# 不占用贴身按键的冷却。玩家可以在引路方向或返回后从另一侧叫名。
	if absf(dx) <= GAP:
		return
	call_start = child.position
	meeting = Vector2(player.position.x / 2.0 - signf(dx) * GAP, street_y)
	call_name(-signf(dx))
	set_beat("listen")

func accompany(dt: float) -> void:
	var x := player.position.x * 0.5
	var side := signf(x - child.position.x)
	if beat == "listen":
		if elapsed < 0.26:
			return
		# 用原表第 2、3 格先转头，再动脚。回身朝右时整格镜像。
		step.visible = true
		wait_pose.visible = false
		step.flip_h = side > 0.0
		step.frame = 2 if elapsed < 0.51 else 3
		if elapsed < CALL_SECONDS:
			return
		end_call()
		set_beat("return")
	if beat == "return":
		var point := child.position.move_toward(destination(), 101.0 * dt)
		take_step(point.x, point.y, side)
		if point.is_equal_approx(meeting):
			player.set_physics_process(true)
			set_beat("follow")
	elif beat == "follow":
		var cx := child.position.x
		if absf(x - cx) > GAP:
			cx = move_toward(cx, x - side * GAP, 104.0 * dt)
		take_step(cx, street_y, side)


func destination() -> Vector2:
	return meeting
