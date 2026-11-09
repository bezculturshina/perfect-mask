extends Camera3D

@onready var camera_pivot: Node3D = $".."
@onready var camera_3d: Camera3D = $"."
@onready var player: CharacterBody3D = $"../.."


const MOUSE_SENTENSIVITY : float = 0.005
const ANGLE = deg_to_rad(85.0)

const WALL_ROTATION_ANGLE : float = 10
const SHAKE_ANGLE : float = 5

var base_camera_x_rotation : float = 0

func _ready() -> void:
   # захват мыши
	#Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	#camera_3d.rotation.z = SHAKE_ANGLE
	base_camera_x_rotation = camera_pivot.rotation.x
	
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var camera_pivot_rotation_y_buffer = camera_pivot.rotation.y 
		camera_pivot.rotation.y -= event.relative.x * MOUSE_SENTENSIVITY
		if player.is_wall_running:
			var cam_forvard := -camera_pivot.global_transform.basis.z 
			cam_forvard.y = 0
			cam_forvard = cam_forvard.normalized()
			var theta := rad_to_deg(cam_forvard.angle_to(player.wall_run_direction))
			if theta > 70:
				player.is_wall_running = false
				player.wall_jump_timer = 1.25
				
		

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion = event.relative
		# поворот камеры крестом - куда сильнее отклонилась мышь
		if abs(motion.x) > abs(motion.y):
			motion.y = 0  # только горизонталь
		else:
			motion.x = 0  # только вертикаль
		
		var new_x_rotation = camera_pivot.rotation.x - event.relative.y * MOUSE_SENTENSIVITY
		
		camera_pivot.rotation.x = clamp(
			new_x_rotation,
			base_camera_x_rotation - ANGLE, # Нижний предел (смотреть вниз)
			base_camera_x_rotation + ANGLE  # Верхний предел (смотреть вверх)
		)
		
		
func _process(delta: float) -> void:
	var target_angle := 0
	if player.is_wall_running:
		camera_3d.rotation.z = lerp_angle(rotation.z, deg_to_rad(WALL_ROTATION_ANGLE), 2 * delta)
	else:
		camera_3d.rotation.z = lerp_angle(rotation.z, deg_to_rad(target_angle), 2 * delta)
