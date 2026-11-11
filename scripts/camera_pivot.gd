extends Camera3D

@onready var camera_pivot: Node3D = $".."
@onready var camera_3d: Camera3D = $"."
@onready var player = $"../.."


const MOUSE_SENTENSIVITY : float = 0.005
const ANGLE = deg_to_rad(85.0)

const WALL_ROTATION_ANGLE : float = 7
const SHAKE_ANGLE : float = 5

var base_camera_x_rotation : float = 0

# покачивание камеры
const BOB_FREQUENCY : float = 12
const BOB_AMPLITUDE : float = 0.15
const BOB_SMOOTHNESS : float = 10
var bob_time : float = 0.0
var base_camera_position : Vector3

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
	var target_angle := 0.0

	if player.is_wall_running:
		var camera_right := camera_pivot.global_transform.basis.x
		var wall_side := camera_right.dot(player.active_wall_normal)

		if wall_side > 0.0:
			target_angle = -deg_to_rad(WALL_ROTATION_ANGLE)
		else:
			target_angle = deg_to_rad(WALL_ROTATION_ANGLE)

	camera_3d.rotation.z = lerp_angle(
		camera_3d.rotation.z,
		target_angle,
		clamp(8.0 * delta, 0.0, 1.0)
	)
	
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()

	var is_running : bool = (
		player.is_on_floor()
		and horizontal_speed > 1.0
		and not player.is_wall_running
		and player.dash_timer <= 0.0
	)

	var target_y := base_camera_position.y

	if is_running:
		bob_time += delta * BOB_FREQUENCY
		target_y += sin(bob_time) * BOB_AMPLITUDE
	else:
		bob_time = 0.0

	camera_3d.position.y = lerpf(
		camera_3d.position.y,
		target_y,
		clamp(BOB_SMOOTHNESS * delta, 0.0, 1.0)
	)
	
	#print("Camera Y: ", camera_3d.position.y)
