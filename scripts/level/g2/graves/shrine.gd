extends "res://scripts/level/g2/graves/pair.gd"
## 幼魂先等门，跨过门槛后才缩入门内。灯落在石面，印留在掌中。
const FOOT := Vector2(538, 430)
const WAIT := Vector2(608, 417)
const SILL := Vector2(680, 395)
const INWARD := Vector2(708, 381)
const INSIDE := Vector2(769, 358)
@onready var door: Sprite2D = $Art/Door
@onready var stone: Sprite2D = $Art/Stone
@onready var insert: CanvasLayer = $Insert
@onready var name_layer: Label = $Insert/Close/Inscription/FatherName

func _ready() -> void:
	prepare_light()
	setup(Vector2(231, FOOT.y))
	set_beat("arrive")
	take_step(260, FOOT.y)
	door.frame = 0
	frame_road()

func interact() -> void:
	if beat == "quiet":
		player.hide()
		$Art/Kneel.show()
		hand.position = stone.position - Vector2(0, 18)
		hand.show()
		$Art/Pool.show()
		set_beat("lower")
	elif beat == "rest":
		show_seal()

func show_seal() -> void:
	insert.show()
	set_beat("closeup")

func cross_to(target: Vector2, distance: float) -> bool:
	var pos := child.position.move_toward(target, distance)
	take_step(pos.x, pos.y)
	return pos.is_equal_approx(target)

func advance(dt: float) -> void:
	var x := player.position.x * 0.5
	match beat:
		"arrive":
			var t := smoothstep(445, FOOT.x, x)
			var pos := Vector2(x + GAP + 41 * t, FOOT.y - 13 * t)
			cross_to(pos, dt * 115.0)
			if x >= FOOT.x - 0.1:
				lock_pose(1)
				set_beat("wait_door")
		"wait_door":
			if cross_to(WAIT, dt * 95) and elapsed >= 0.65:
				door.frame = 1
				$Art/Slit.hide()
				set_beat("open")
		"open":
			if elapsed >= 0.22:
				door.frame = 2
				set_beat("cross")
		"cross":
			if cross_to(SILL, dt * 85):
				set_beat("sill")
		"sill":
			if cross_to(INWARD, dt * 64):
				set_beat("enter")
		"enter":
			var inside := cross_to(INSIDE, dt * 57)
			var t := inverse_lerp(INWARD.x, INSIDE.x, child.position.x)
			child.scale = Vector2.ONE * lerpf(0.8, 0.52, t)
			if inside:
				child.hide()
				set_beat("shut")
		"shut":
			if elapsed >= 0.48:
				door.frame = 0
				$Art/Slit.show()
				set_beat("quiet")
			elif elapsed >= 0.25:
				door.frame = 1
		"lower":
			if elapsed >= 0.77:
				$Art/Kneel.hide()
				$Art/Inspect.show()
				$Art/Seal.show()
				set_beat("inspect")
		"inspect":
			if elapsed >= 1.65:
				show_seal()
		"closeup":
			if elapsed >= 3.1:
				insert.hide()
				set_beat("rest")

func frame_road() -> void:
	aim(768 + 384 * smoothstep(250, FOOT.x, player.position.x * 0.5), 590)

func _process(_dt: float) -> void:
	frame_road()
