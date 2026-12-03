extends Node2D

@onready var far: Parallax2D = $Ridge02
@onready var middle: Parallax2D = $Ridge01
@onready var near_ridge: Parallax2D = $Ridge00
@onready var near_rect: ColorRect = $Ridge00/MountainAndMist

@onready var _ground_y: float = near_rect.offset_bottom


func place_for_chapter(drop_y: float, ground_y: float) -> void:
	_ground_y = ground_y
	for layer: Parallax2D in [far, middle, near_ridge]:
		layer.scroll_offset.y = drop_y


func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_align_mist)
	_align_mist()


func _align_mist() -> void:
	_align_pair(far, middle)
	_align_pair(middle, near_ridge)
	var road_in_rect := near_rect.get_global_transform().affine_inverse() * to_global(Vector2(0, _ground_y))
	near_rect.material.set_shader_parameter("road_foot_v", road_in_rect.y / near_rect.size.y)


func _align_pair(back: Parallax2D, front: Parallax2D) -> void:
	# Both paintings share a mirrored repeat. Track the foreground silhouette as the camera scrolls.
	var offset_u := (back.position.x - front.position.x) / back.repeat_size.x
	var material: ShaderMaterial = back.get_node("MountainAndMist").material
	material.set_shader_parameter("front_u_offset", offset_u)
