extends Node2D
## G1 末组三关共用 G0 的真实移动、灯位和脚锚。关卡切换仅在试装场景内有效。
const ENTRIES := [
	"res://scenes/level/g1/passage/ch01_sc02_alley.tscn",
	"res://scenes/level/g1/passage/ch01_sc05_ferry_night.tscn",
	"res://scenes/level/g1/passage/ch01_sc06_yin_yang_fork.tscn",
]
@onready var player: Player = $Player
@onready var sister: Soul = $Sister
@onready var lens: Camera2D = $Lens
@onready var body: AnimatedSprite2D = $Player/Visual
@onready var spirit: Node2D = $Sister/Visual

var age := 0.0
var beat := "start"

func start_at(foot: Vector2, soul_x: float, live_soul := false) -> void:
	process_priority = 30
	process_physics_priority = 20
	$Player/Camera.enabled = false
	lens.make_current()
	player.position = foot * 2.0
	player.set_process_unhandled_input(false)
	sister.position = Vector2(soul_x * 2.0, player.position.y)
	sister.setup(player.lamp)
	if not live_soul:
		sister.set_physics_process(false)
		sister.set_process(false)
		spirit.position = Vector2(0,-36)
		$Sister/Visual/Halo.scale = Vector2(1.1,0.96)
		$Sister/Visual/Halo.color = Color(0.73,0.84,0.8,0.13)

func aim(at_x: float, at_y: float, world_width := 1920.0) -> void:
	lens.position = Vector2(clampf(at_x,768.0,world_width-768.0),clampf(at_y,432.0,648.0))
	lens.force_update_scroll()

func follow_soul(dt: float, target_x: float, ground: float) -> void:
	sister.position.x = move_toward(sister.position.x,target_x,GameConfig.V_SOUL*dt)
	sister.position.y = ground
	spirit.position = Vector2(0,-36.0+sin(age*5.6)*3.0)

static func shortcut(event: InputEvent, tree: SceneTree, level: int) -> void:
	if event.is_action_pressed("restart"):
		tree.change_scene_to_file(ENTRIES[level])
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_1,KEY_2,KEY_3]:
		tree.change_scene_to_file(ENTRIES[event.keycode-KEY_1])

func _unhandled_input(event: InputEvent) -> void:
	shortcut(event,get_tree(),ENTRIES.find(scene_file_path))

