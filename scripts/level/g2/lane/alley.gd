extends "res://scripts/level/g2/lane/lane.gd"
## 主角往左走。孩子起初并行，路过穿门时被右侧抽绳声吸引。
const GRIP := [Vector2(23,59), Vector2(80,74)]
const WATCH := Vector2(695,429)
@onready var play: Sprite2D = $Art/Yard/Play
@onready var cord: Sprite2D = $Art/Yard/Cord
@onready var top: Sprite2D = $Art/Yard/Top

func _ready() -> void:
	street_y = 449.0
	setup(Vector2(597, street_y))
	lock_pose(-1)
	player.set_physics_process(true)
	set_beat("arrive")
	take_step(626, 445, -1.0)
	animate_game()
	aim(1070, 608)

func animate_game() -> void:
	# 收绳、蓄手、抽出、观察。绳头随掌心，陀螺独立旋动，叫名不会重置游戏。
	var phase := fmod(age, 1.46)
	var pull := phase >= 0.25 and phase < 1.24
	play.frame = 1 if pull else 0
	cord.frame = play.frame
	cord.position = play.position + play.offset + GRIP[play.frame]
	# 绳头在收手前仍落在路面，避免绳子在两次抽动之间消失。
	top.frame = int(age / 0.11) % 3
	var orbit := phase * TAU / 1.46
	top.position = Vector2(745 + roundf(5 * sin(orbit - 1.3)), 445 + roundf(1.5 * cos(orbit)))

func advance(dt: float) -> void:
	animate_game()
	var x := player.position.x * 0.5
	if beat == "arrive":
		var cx := move_toward(child.position.x, x + GAP, dt * 105.0)
		take_step(cx, 445, -1.0)
		if x <= 548:
			set_beat("notice")
	elif beat == "notice":
		wait_pose.hide()
		step.show()
		step.flip_h = true
		step.frame = 2 if elapsed < 0.19 else 3
		if elapsed >= 0.37:
			set_beat("lure")
	elif beat == "lure":
		var p := child.position.move_toward(WATCH, dt * 90.0)
		take_step(p.x, p.y, 1.0)
		if p.is_equal_approx(WATCH):
			set_beat("wait")
	elif beat == "wait":
		take_step(WATCH.x, WATCH.y, 1.0)
	else:
		accompany(dt)

func _process(_dt: float) -> void:
	# 叫名时左门和右侧玩伴同屏，同行后再让暖窗退出画面。
	var x := player.position.x / 2.0
	var focus := maxf(x, child.position.x - 208)
	aim(768 + 302 * smoothstep(205, 598, focus), 608)
	$Art/Night.position.x = -63 + (lens.position.x - 768) * 0.145
