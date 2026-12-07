extends "res://scripts/level/g2/child/guide.gd"
## 第二章收尾试装。沿用前三关的输入、钟声冷却和 G0 人物坐标。
const GRAVES := [
	"res://scenes/level/g2/graves/ch02_sc06_mass_graves.tscn",
	"res://scenes/level/g2/graves/ch02_sc07_lonely_grave.tscn",
]
const GAP := 29.0

func prepare_light() -> void:
	# 姿势换成原稿时，沿用实机灯的径向纹理及半径。灯焰落到石面后光照稍低。
	var source := $Player/Lamp/Light as PointLight2D
	var light := PointLight2D.new()
	light.name = "Light"
	hand.add_child(light)
	light.position = Vector2(0, 10)
	light.texture = source.texture
	light.texture_scale = source.texture_scale
	light.scale = source.global_scale / hand.global_scale
	light.color = source.color
	light.energy = source.energy * (0.8 if has_node("Art/Stone") else 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_1, KEY_2]:
			get_tree().change_scene_to_file(GRAVES[event.keycode - KEY_1])
			return
		if event.keycode == KEY_3:
			return
	super(event)
