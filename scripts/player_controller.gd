extends CharacterBody3D

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera_3d: Camera3D = $CameraPivot/Camera3D
@onready var player_mesh: MeshInstance3D = $PlayerMesh

@onready var wall_shape_cast: ShapeCast3D = $WallShapeCast3D

# без комментариев
const SPEED : float = 10

# тонкая настройка переменной высоты прыжка
const JUMP_VELOCITY : float = 8
const JUMP_CUT_MULTIPLIER : float = 0.35
const DASH_VERTICAL_SPEED : float = 3
const MAX_UPWARD_SPEED : float = 18
const DASH_SPEED : float = 18
const DASH_DURATION : float = 0.1

# бег по стенам
const WALL_RUN_GRAVITY : float = 0
var is_wall_running : bool = false
var active_wall_normal : Vector3 = Vector3.ZERO
var wall_run_direction : Vector3 = Vector3.ZERO

# чтобы не прыгать по одной стене постоянно
const WALL_JUMP_TIMER_LIMIT : float = 0.55
var wall_jump_timer : float = 0

# что за платформер без кайот таймера
const COYOTE_TIME : float = 0.15
var coyote_timer : float = 0
const WALL_COYOTE_LIMIT : float = 0.1 
var wall_coyote_counter : float = 0

# всякое для деша
var dash_vertical_velocity : float = 0
var dash_timer : float = 0
var dash_cooldown_timer : float = 0
var max_dash_count : int = 1
var dash_count : int
var dash_cooldown : float = 0.75
var dash_dir : Vector3 = Vector3.ZERO


func _physics_process(delta: float) -> void:
	
	if is_on_floor():
		coyote_timer = COYOTE_TIME
	else:
		coyote_timer -= delta
		
	if wall_jump_timer > 0:
		wall_jump_timer -= delta
		if wall_jump_timer < 0:
			wall_jump_timer = 0
			
	# Управление таймерами рывка
	if dash_timer > 0:
		dash_timer -= delta
		if dash_timer <= 0:
			dash_timer = 0

		
	if dash_cooldown_timer > 0:
		dash_cooldown_timer -= delta
	elif is_on_floor() and dash_count < max_dash_count:
		dash_count = max_dash_count
		
	# 1. Проверяем наличие стен рядом 
	var wall_detected := false
	var current_normal := Vector3.ZERO
	
	wall_shape_cast.force_shapecast_update()
	if wall_shape_cast.is_colliding():
		for i in range(wall_shape_cast.get_collision_count()):
			var collider := wall_shape_cast.get_collider(i)

			if collider.is_in_group("wall") and abs(wall_shape_cast.get_collision_normal(i).y) < 0.2:
				#print(collider.name, " | ", wall_shape_cast.get_collision_normal(i))
				wall_detected = true
				current_normal = wall_shape_cast.get_collision_normal(i)
				break

	var input_dir := Input.get_vector("left", "right", "forward", "back")
	
	var cam_forward := -camera_pivot.global_transform.basis.z
	cam_forward.y = 0
	cam_forward = cam_forward.normalized()
	
	var just_jump : bool = false
	
	if wall_detected:
		wall_coyote_counter = WALL_COYOTE_LIMIT
	elif wall_coyote_counter > 0:
		wall_coyote_counter -= delta
	
	# Проверка на выход из бега по стене
	if is_wall_running:
		if is_on_floor():
			is_wall_running = false
		elif not wall_detected:
			velocity = velocity + Vector3.UP * JUMP_VELOCITY
			is_wall_running = false
			just_jump = true
			wall_jump_timer = WALL_JUMP_TIMER_LIMIT
		else:
			active_wall_normal = current_normal
			wall_run_direction = wall_run_direction.slide(active_wall_normal).normalized()

	# Условия активации бега по стене (нельзя бежать по стене во время рывка)
	elif wall_detected and not is_on_floor() and  wall_jump_timer <= 0 and dash_timer <= 0:
		is_wall_running = true
		active_wall_normal = current_normal
		velocity.y = 0
		dash_count = max_dash_count
		wall_run_direction = cam_forward.slide(active_wall_normal).normalized()


	# 2. Обработка гравитации и прыжков
	if not is_on_floor():
		if dash_timer > 0:
			# Во время рывка отключаем гравитацию, чтобы лететь ровно вперед
			#velocity.y = 0
			pass 
		elif is_wall_running:
			velocity.y = move_toward(velocity.y, 0, WALL_RUN_GRAVITY * delta)
		else:
			velocity += get_gravity() * delta

	# Прыжок (обычный или от стены)
	if Input.is_action_just_pressed("jump") and dash_timer <= 0:
		if is_wall_running:
			velocity = active_wall_normal * 7.0 + Vector3.UP * JUMP_VELOCITY
			is_wall_running = false
			just_jump = true 
			wall_jump_timer = WALL_JUMP_TIMER_LIMIT
		elif is_on_floor() or coyote_timer > 0:
			velocity.y = JUMP_VELOCITY
			coyote_timer = 0
			just_jump = true 
	if Input.is_action_just_released("jump") and velocity.y > 0 and dash_timer <= 0:
		#print("До сокращения: ", velocity.y)
		velocity.y *= JUMP_CUT_MULTIPLIER
		#print("После сокращения: ", velocity.y)
	#print("velocity.y - ", velocity.y)
	
	var horizontal_speed := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	# Активация рывка по нажатию клавиши
	if Input.is_action_just_pressed("dash") and dash_count > 0 and dash_timer <= 0 and horizontal_speed > 0.5:
		dash_timer = DASH_DURATION
		dash_cooldown_timer = dash_cooldown
		dash_count -= 1
		is_wall_running = false # Прерываем бег по стене при рывке
		
		cam_forward = -camera_pivot.global_transform.basis.z.normalized()

		var flat_forward := cam_forward
		flat_forward.y = 0
		flat_forward = flat_forward.normalized()

		var flat_right := camera_pivot.global_transform.basis.x
		flat_right.y = 0
		flat_right = flat_right.normalized()
		
		# Вычисляем направление рывка 
		var dash_input = Input.get_vector("left", "right", "forward", "back")
		if dash_input.length_squared() > 0:
			# Движение в плоскости камеры с учетом WSAD
			dash_dir = (flat_forward * -dash_input.y + flat_right * dash_input.x).normalized()
		else:
			dash_dir = flat_forward
			
		var vertical_input = max(-dash_input.y, 0.0)
		dash_dir.y = clamp(
			cam_forward.y * vertical_input,
			-1.0,
			1.0
		)
		
		dash_vertical_velocity = clamp(
			velocity.y + dash_dir.y * DASH_VERTICAL_SPEED,
			-DASH_VERTICAL_SPEED,
			MAX_UPWARD_SPEED
		)
		
		velocity.y = dash_vertical_velocity
		
		
		print("Dash direction: ", dash_dir)
		print("Vertical speed: ", dash_dir.y * DASH_VERTICAL_SPEED)

	# 3. Расчет движения
	var direction := Vector3.ZERO
	
	if dash_timer > 0:
		direction = dash_dir
	elif is_wall_running:
		direction = wall_run_direction
		if direction.length_squared() > 0.001:
			var look_target := global_position + direction
			player_mesh.look_at(look_target, Vector3.UP)
	elif wall_jump_timer > 0:
		direction = Vector3.ZERO
	elif not just_jump:
		direction = camera_pivot.global_transform.basis * Vector3(input_dir.x, 0, input_dir.y)
		direction.y = 0
		direction = direction.normalized()
		if direction:
			#player_mesh.basis = camera_pivot.basis
			player_mesh.rotation.y = camera_pivot.rotation.y

	# Применение скорости
	if dash_timer > 0:
		# Фиксированная высокая скорость рывка
		velocity.x = dash_dir.x * DASH_SPEED
		velocity.y = dash_dir.y * dash_vertical_velocity
		velocity.z = dash_dir.z * DASH_SPEED
	elif wall_jump_timer > 0:
		var air_dir := camera_pivot.basis * Vector3(input_dir.x, 0, input_dir.y)
		air_dir.y = 0
		air_dir = air_dir.normalized()
		if air_dir:
			velocity.x = move_toward(velocity.x, air_dir.x * SPEED, SPEED * delta * 2.0)
			velocity.z = move_toward(velocity.z, air_dir.z * SPEED, SPEED * delta * 2.0)
	elif not just_jump:
		if direction:
			velocity.x = direction.x * SPEED
			velocity.z = direction.z * SPEED
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED)
			velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
	
