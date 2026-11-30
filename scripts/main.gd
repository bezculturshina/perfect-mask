#extends Node3D
#
#@onready var player: CharacterBody3D = $Player
#@onready var spawn_point: Marker3D = $TutorialLevel/Geometry/Start/SpawnPoint
#@onready var camera_pivot: Node3D = $Player/CameraPivot
#
#
#func _ready() -> void:
	#player.global_position = spawn_point.global_position
	#player.velocity = Vector3.ZERO
#
	#camera_pivot.global_rotation = Vector3(
		#0.0,
		#spawn_point.global_rotation.y,
		#0.0
	#)

extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var camera_pivot: Node3D = $Player/CameraPivot

@onready var spawn_point: Marker3D = get_tree().get_first_node_in_group("spawn_point") as Marker3D


func _ready() -> void:
	if spawn_point == null:
		push_error("SpawnPoint not found")
		return

	player.global_position = spawn_point.global_position
	player.velocity = Vector3.ZERO

	camera_pivot.global_rotation = Vector3(
		0.0,
		spawn_point.global_rotation.y,
		0.0
	)
