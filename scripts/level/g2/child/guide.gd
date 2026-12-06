extends Node2D
## G2 独立试装。人物和物理用 W，Art 子树的地线、跟随点和挂点用 A。
const ENTRY := [
	"res://scenes/level/g2/child/ch02_sc03_river_lights.tscn",
	"res://scenes/level/g2/child/ch02_sc04_stone_bridge.tscn",
	"res://scenes/level/g2/child/ch02_sc05_mortuary.tscn",
]
const CALL_SECONDS := 0.85
const COOLDOWN := 12.0
@onready var player: Player = $Player
@onready var body: AnimatedSprite2D = $Player/Visual
@onready var child: Node2D = $Art/Child
@onready var step: Sprite2D = $Art/Child/Step
@onready var wait_pose: Sprite2D = $Art/Child/Wait
@onready var hand: Node2D = $Art/Hand
@onready var lens: Camera2D = $Lens
var age := 0.0
var elapsed := 0.0
var beat := "wait"
var calls := 0
var cooldown := 0.0
var lit := true
var last_x := 0.0
var stride := 0.0

func setup(foot: Vector2) -> void:
	process_priority = 30
	process_physics_priority = 20
	$Player/Camera.enabled = false
	$Player/Bell.hide()
	player.position = foot*2.0
	player.set_process_unhandled_input(false)
	last_x = child.position.x
	lens.make_current()

func set_beat(value: String) -> void:
	beat = value
	elapsed = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1,KEY_2,KEY_3]:
		get_tree().change_scene_to_file(ENTRY[event.keycode-KEY_1])
	elif event.is_action_pressed("bell") and cooldown <= 0.0:
		attempt_call()
	elif event.is_action_pressed("interact"):
		interact()

func attempt_call() -> void:
	pass

func interact() -> void:
	pass

func _physics_process(dt: float) -> void:
	age += dt
	elapsed += dt
	cooldown = maxf(0.0,cooldown-dt)
	advance(dt)

func advance(_dt: float) -> void:
	pass

func lock_pose(side: float) -> void:
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO
	player.facing_dir = side
	player.lamp.set_facing(side)
	player.lamp.position.x = side*absf(player.lamp.position.x)
	body.flip_h = side<0.0
	body.rotation = 0.0
	body.speed_scale = 1.0
	body.play("idle")

func call_name(side: float, with_lamp := true) -> void:
	lock_pose(side)
	calls += 1
	cooldown = COOLDOWN
	player.hide()
	var pose := $Art/Call as Sprite2D
	pose.position = player.position/2.0
	pose.flip_h = side<0.0
	pose.show()
	hand.position = pose.position+Vector2(side,-22.0)
	hand.visible = with_lamp

func end_call() -> void:
	$Art/Call.hide()
	hand.hide()
	player.show()

func take_step(x: float, y: float, face := 1.0, raised := false) -> void:
	var dx := x-last_x
	stride += absf(dx)
	last_x = x
	child.position = Vector2(x,y)
	var moving := absf(dx)>0.001
	step.visible = moving or raised
	wait_pose.visible = not step.visible
	step.frame = (int(stride/7.5)%2) if moving else 1
	step.flip_h = (dx<0.0) if moving else (face<0.0)
	wait_pose.flip_h = face<0.0

func aim(x: float, y: float) -> void:
	lens.position = Vector2(clampf(x,768,1152),clampf(y,432,648))
	lens.force_update_scroll()
	$Art/Hand/Lamp.frame = int(age/0.22)%2
	$Art/Hand/Glow.modulate.a = 0.92+sin(age*4.8)*0.08
