extends Node2D

@onready var far: Parallax2D = $Ridge02
@onready var middle: Parallax2D = $Ridge01
@onready var near_ridge: Parallax2D = $Ridge00


func _ready() -> void:
	RenderingServer.frame_pre_draw.connect(_align_mist)
	_align_mist()


func _align_mist() -> void:
	_align_pair(far, middle)
	_align_pair(middle, near_ridge)


func _align_pair(back: Parallax2D, front: Parallax2D) -> void:
	# Both paintings share a mirrored repeat. Track the foreground silhouette as the camera scrolls.
	var offset_u := (back.position.x - front.position.x) / back.repeat_size.x
	var material: ShaderMaterial = back.get_node("MountainAndMist").material
	material.set_shader_parameter("front_u_offset", offset_u)
