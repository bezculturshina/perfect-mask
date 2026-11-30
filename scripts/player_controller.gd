extends CharacterBody3D

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera_3d: Camera3D = $CameraPivot/Camera3D
@onready var player_mesh: MeshInstance3D = $PlayerMesh

@onready var wall_shape_cast: ShapeCast3D = $WallShapeCast3D

@onready var body_collision: CollisionShape3D = $BodyCollision
@onready var stand_check: ShapeCast3D = $StandCheck

@onready var grapple_ray: RayCast3D = $CameraPivot/Camera3D/GrappleRay
@onready var crosshair_dot: ColorRect = $CrosshairUI/Dot

@onready var dash_label: Label = $CrosshairUI/CooldownHUD/Panel/VBox/DashLabel
@onready var dash_bar: ProgressBar = $CrosshairUI/CooldownHUD/Panel/VBox/DashBar
@onready var grapple_label: Label = $CrosshairUI/CooldownHUD/Panel/VBox/GrappleLabel
@onready var grapple_bar: ProgressBar = $CrosshairUI/CooldownHUD/Panel/VBox/GrappleBar



# бег
const SPEED : float = 12

var dash_horizontal_speed : float = 0
const GROUND_DECELERATION : float = 30


# тонкая настройка переменной высоты прыжка
const JUMP_VELOCITY : float = 7
const JUMP_CUT_MULTIPLIER : float = 0.35
const MAX_UPWARD_SPEED : float = 15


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
const DASH_SPEED : float = 23
const DASH_DURATION : float = 0.15
const DASH_UPWARD_CURVE : float = 2
var dash_cooldown : float = 0.75
var dash_vertical_velocity : float = 0
var dash_timer : float = 0
var dash_cooldown_timer : float = 0
var max_dash_count : int = 1
var dash_count : int
var dash_dir : Vector3 = Vector3.ZERO


# буфер ввода
const INPUT_BUFFER_TIME : float = 0.15
var input_buffer : Dictionary = {}
var buffered_jump_released : bool = false
var jump_can_be_cut : bool = false


# приседания
const CROUCH_SPEED : float = 4
const CROUCH_TRANSITION_SPEED : float = 10
const CROUCH_HEIGHT : float = 1
const STAND_HEIGHT : float = 1.795
var is_crouching : bool = false
var stand_camera_height : float

const STAND_COLLISION_Y : float = -0.572
const CROUCH_COLLISION_Y : float = -0.9695


# скольжение
const SLIDE_MIN_SPEED : float = 3
const SLIDE_START_BOOST : float = 3
const SLIDE_FRICTION : float = 25
const SLIDE_SLOPE_ACCELERATION : float = SLIDE_FRICTION * 1.5
const SLIDE_MAX_SPEED : float = 26
var is_sliding : bool = false
var slide_velocity : Vector3 = Vector3.ZERO
var slide_ready : bool = true

const AIR_ACCELERATION : float = 12
const AIR_TURN_ACCELERATION : float = 45
const AIR_FRICTION : float = 1

const SLIDE_STEERING : float = 14


# крюк (Будь ты проклят, Человек Паук)
const GRAPPLE_RANGE : float = 45
const CROSSHAIR_DEFAULT_COLOR : Color = Color.WHITE
const CROSSHAIR_TARGET_COLOR : Color = Color.CYAN
const CROSSHAIR_COOLDOWN : Color = Color.ORANGE
var grapple_target_available : bool = false
var grapple_target_point : Vector3 = Vector3.ZERO

const GRAPPLE_SPEED : float = 40
const GRAPPLE_ACCELERATION : float = 65
const GRAPPLE_STOP_DISTANCE : float = 7

var is_grappling : bool = false
var grapple_point : Vector3 = Vector3.ZERO
var grapple_stuck_time: float = 0

const GRAPPLE_COOLDOWN : float = 1.5
var grapple_cooldown_timer : float = 0


func _process(_delta: float) -> void:
	update_cooldown_hud()

func _physics_process(delta: float) -> void:
	
	update_grapple_target()
	
	if Input.is_action_just_pressed("grapple") and not is_grappling:
		start_grapple()
		
	if (
		is_grappling
		and Input.is_action_just_pressed("dash")
		and dash_count > 0
		and dash_timer <= 0.0
	):
		stop_grapple()
		buffer_action(&"dash")
		
		
	if grapple_cooldown_timer > 0.0:
		grapple_cooldown_timer = max(
			grapple_cooldown_timer - delta,
			0.0
		)

	if is_grappling:
		update_grapple(delta)
		move_and_slide()
		
		if get_position_delta().length() < 0.005:
			grapple_stuck_time += delta
		else:
			grapple_stuck_time = 0.0

		if grapple_stuck_time > 0.2:
			stop_grapple()
		
		update_input_buffer(delta)
		return
	
		
	if Input.is_action_just_pressed("jump"):
		buffer_action(&"jump")
		buffered_jump_released = false
	if Input.is_action_just_released("jump"):
		if has_buffered_action(&"jump"):
			buffered_jump_released = true
	if Input.is_action_just_pressed("dash"):
		buffer_action(&"dash")
		
		
	var wants_crouch := Input.is_action_pressed("crouch")

	stand_check.force_shapecast_update()
	var can_stand := not stand_check.is_colliding()

	is_crouching = (
		(wants_crouch and is_on_floor())
		or (is_sliding and is_on_floor())
		or not can_stand
	)

	var box_shape := body_collision.shape as BoxShape3D

	if is_crouching:
		box_shape.size.y = CROUCH_HEIGHT
		body_collision.position.y = CROUCH_COLLISION_Y
	else:
		box_shape.size.y = STAND_HEIGHT
		body_collision.position.y = STAND_COLLISION_Y

	var target_camera_y := stand_camera_height

	if is_crouching:
		target_camera_y -= 0.5

	camera_pivot.position.y = lerpf(
		camera_pivot.position.y,
		target_camera_y,
		clamp(CROUCH_TRANSITION_SPEED * delta, 0.0, 1.0)
	)
	
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var horizontal_speed := horizontal_velocity.length()

# Начало скольжения
	if not Input.is_action_pressed("crouch"):
		slide_ready = true

	if (
		Input.is_action_pressed("crouch")
		and slide_ready
		and not is_sliding
		and is_on_floor()
		and horizontal_speed >= SLIDE_MIN_SPEED
		and dash_timer <= 0.0
	):
		is_sliding = true
		slide_ready = false

		slide_velocity = horizontal_velocity.normalized() * min(
			horizontal_speed + SLIDE_START_BOOST,
			SLIDE_MAX_SPEED
		)

# Завершение скольжения
	if is_sliding:
		if not Input.is_action_pressed("crouch"):
			is_sliding = false
		elif slide_velocity.length() < 1.0 and is_on_floor():
			is_sliding = false
	
	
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
	var jumped_from_slide: bool = false
	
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
	if has_buffered_action(&"jump") and dash_timer <= 0:
		if is_wall_running:
			#velocity = active_wall_normal * 7.0 + Vector3.UP * JUMP_VELOCITY
			var wall_jump_normal := active_wall_normal
			wall_jump_normal.y = 0.0
			wall_jump_normal = wall_jump_normal.normalized()

			velocity.y = 0.0
			velocity = velocity.slide(wall_jump_normal)
			velocity += wall_jump_normal * 7.0
			velocity.y = JUMP_VELOCITY
			
			is_wall_running = false
			just_jump = true
			wall_jump_timer = WALL_JUMP_TIMER_LIMIT

			jump_can_be_cut = true

			if buffered_jump_released:
				velocity.y *= JUMP_CUT_MULTIPLIER
				jump_can_be_cut = false

			consume_action(&"jump")
			buffered_jump_released = false

		elif is_on_floor() or coyote_timer > 0:
			velocity.y = JUMP_VELOCITY
			coyote_timer = 0
			just_jump = true

			jump_can_be_cut = true

			if buffered_jump_released:
				velocity.y *= JUMP_CUT_MULTIPLIER
				jump_can_be_cut = false

			consume_action(&"jump")
			buffered_jump_released = false


# Сокращение высоты прыжка при отпускании Space
	if (
		Input.is_action_just_released("jump")
		and jump_can_be_cut
		and velocity.y > 0
		and dash_timer <= 0
	):
		velocity.y *= JUMP_CUT_MULTIPLIER
		jump_can_be_cut = false
	
	
	
	var horizontal_speed_2 := Vector2(get_real_velocity().x, get_real_velocity().z).length()
	var can_dash := not is_on_floor() or horizontal_speed_2 > 0.5
	# Активация рывка по нажатию клавиши
	if has_buffered_action(&"dash") and dash_count > 0 and dash_timer <= 0 and can_dash:
		consume_action(&"dash")
		dash_timer = DASH_DURATION
		dash_cooldown_timer = dash_cooldown
		dash_count -= 1
		is_wall_running = false
		jump_can_be_cut = false

		var camera_forward := -camera_pivot.global_transform.basis.z.normalized()
		var camera_right := camera_pivot.global_transform.basis.x.normalized()

		var dash_input := Input.get_vector("left", "right", "forward", "back")

		if dash_input.length_squared() > 0:
			dash_dir = (
				camera_forward * -dash_input.y
				+ camera_right * dash_input.x
			).normalized()
		else:
			dash_dir = camera_forward

		var dash_horizontal_dir := Vector3(
			dash_dir.x,
			0.0,
			dash_dir.z
		)

		var previous_horizontal_velocity := Vector3(
			velocity.x,
			0.0,
			velocity.z
		)

		dash_horizontal_speed = maxf(
			DASH_SPEED * dash_horizontal_dir.length(),
			previous_horizontal_velocity.dot(
			dash_horizontal_dir.normalized()
			)
		)

		is_sliding = false

		var vertical_dash := dash_dir.y * DASH_SPEED

		if dash_input.y > 0.5:
			dash_vertical_velocity = min(velocity.y, JUMP_VELOCITY)
		elif vertical_dash < 0.0:
			dash_vertical_velocity = vertical_dash
		else:
			var upward_factor := pow(
				max(dash_dir.y, 0.0),
				DASH_UPWARD_CURVE
			)

			dash_vertical_velocity = clamp(
				upward_factor * MAX_UPWARD_SPEED,
				0.0,
				MAX_UPWARD_SPEED
			)

		#print("Dash direction: ", dash_dir)
		#print("Vertical speed: ", dash_vertical_velocity)
		#print("Velocity: ", velocity)

	# 3. Расчет движения
	var direction := Vector3.ZERO
	
	if dash_timer > 0:
		direction = dash_dir
	elif is_wall_running:
		direction = wall_run_direction
		if direction.length_squared() > 0.001:
			#var look_target := global_position + direction
			#player_mesh.look_at(look_target, Vector3.UP)
			var flat_direction := direction
			flat_direction.y = 0.0

			if flat_direction.length_squared() > 0.001:
				player_mesh.look_at(
					player_mesh.global_position + flat_direction.normalized(),
					Vector3.UP
				)
	elif is_sliding and is_on_floor():
		#update_slide(delta)
		direction = Vector3.ZERO
	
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
		var flat_dash_dir := Vector3(
			dash_dir.x,
			0.0,
			dash_dir.z
		).normalized()

		velocity.x = flat_dash_dir.x * dash_horizontal_speed
		velocity.y = dash_vertical_velocity
		velocity.z = flat_dash_dir.z * dash_horizontal_speed
		
	elif is_sliding and is_on_floor():
		update_slide(delta)
		
	elif wall_jump_timer > 0:
		var air_dir := camera_pivot.global_transform.basis * Vector3(
			input_dir.x, 0, input_dir.y
			)

		air_dir.y = 0.0
		air_dir = air_dir.normalized()

		var air_velocity := Vector3(
			velocity.x,
			0.0,
			velocity.z
		)

		if air_dir.length_squared() > 0.001:
			var air_speed := maxf(air_velocity.length(), SPEED)
			var target_air_velocity := air_dir * air_speed

			air_velocity = air_velocity.move_toward(
				target_air_velocity,
				AIR_ACCELERATION * delta
			)

		velocity.x = air_velocity.x
		velocity.z = air_velocity.z
	
	elif not just_jump and not jumped_from_slide:
		if not is_on_floor():
		# Управление в воздухе без мгновенной потери инерции
			horizontal_velocity = Vector3(
				velocity.x,
				0.0,
				velocity.z
			)

			if direction.length_squared() > 0.001:
			# Изменяем скорость постепенно, а не устанавливаем SPEED
				var current_speed_along_input := horizontal_velocity.dot(direction)

				if current_speed_along_input < SPEED:
					var acceleration = min(
						AIR_ACCELERATION * delta,
						SPEED - current_speed_along_input
					)

					horizontal_velocity += direction * acceleration
				
				# Поворачиваем существующую инерцию в сторону ввода
				if horizontal_velocity.length_squared() > 0.001:
					var current_speed := horizontal_velocity.length()

					var target_velocity := direction * current_speed

					horizontal_velocity = horizontal_velocity.move_toward(
						target_velocity,
						AIR_TURN_ACCELERATION * delta
					)
			else:
				horizontal_velocity = horizontal_velocity.move_toward(
					Vector3.ZERO,
					AIR_FRICTION * delta
				)

			velocity.x = horizontal_velocity.x
			velocity.z = horizontal_velocity.z

		else:
		# Обычное управление на земле
			var current_speed: float = SPEED

			if is_crouching:
				current_speed = CROUCH_SPEED

			var ground_velocity := Vector3(
				velocity.x,
				0.0,
				velocity.z
			)

			var target_velocity := direction * current_speed

			if ground_velocity.length() > current_speed and not is_crouching:
				ground_velocity = ground_velocity.move_toward(
					target_velocity,
					GROUND_DECELERATION * delta
				)
			else:
				ground_velocity = target_velocity

			velocity.x = ground_velocity.x
			velocity.z = ground_velocity.z


	#if is_sliding:
		#print(
		#"Floor: ", is_on_floor(),
		#" | Wall: ", is_on_wall(),
		#" | Speed: ", slide_velocity.length()
	#)
	
	move_and_slide()
	
	#var real_speed := Vector2(
		#get_real_velocity().x,
		#get_real_velocity().z
	#).length()

	#print(
		#"Speed: ", snappedf(real_speed, 0.01),
		#" | Dash: ", dash_timer > 0,
		#" | Floor: ", is_on_floor()
	#)
	
	
	
	if is_on_floor() and has_buffered_action(&"jump") and dash_timer <= 0:
		velocity.y = JUMP_VELOCITY
		if is_sliding:
			velocity.x = slide_velocity.x
			velocity.z = slide_velocity.z
			is_sliding = false
			jumped_from_slide = true

		jump_can_be_cut = true

		if buffered_jump_released:
			velocity.y *= JUMP_CUT_MULTIPLIER
			jump_can_be_cut = false

		consume_action(&"jump")
		buffered_jump_released = false
		coyote_timer = 0.0
	
	if velocity.y <= 0.0:
		jump_can_be_cut = false

	update_input_buffer(delta)
	
	#if dash_timer > 0:
		#print("DASH ACTIVE | velocity = ", velocity)
	
	
# работа с буфером
func buffer_action(action: StringName) -> void:
	input_buffer[action] = INPUT_BUFFER_TIME
func has_buffered_action(action: StringName) -> bool:
	return input_buffer.get(action, 0.0) > 0.0
func consume_action(action: StringName) -> void:
	input_buffer.erase(action)
func update_input_buffer(delta: float) -> void:
	for action in input_buffer.keys():
		input_buffer[action] -= delta

		if input_buffer[action] <= 0.0:
			input_buffer.erase(action)

func _ready() -> void:
	stand_camera_height = camera_pivot.position.y
	grapple_ray.target_position = Vector3(0, 0, -GRAPPLE_RANGE)
	
	
	
	
func update_slide(delta: float) -> void:
	if is_on_floor():
		var floor_normal := get_floor_normal()
		var slope_direction := Vector3.DOWN.slide(floor_normal)

		var slope_angle := rad_to_deg(
			floor_normal.angle_to(Vector3.UP)
		)

		# Ускорение вниз по склону
		slide_velocity += slope_direction * SLIDE_SLOPE_ACCELERATION * delta

		# Управление A/D
		var steer_input := Input.get_axis("left", "right")

		if abs(steer_input) > 0.01:
			var camera_right := camera_pivot.global_transform.basis.x
			camera_right.y = 0.0
			camera_right = camera_right.normalized()

			slide_velocity += camera_right * steer_input * SLIDE_STEERING * delta

		var friction := SLIDE_FRICTION

		if slope_angle > 5.0:
			friction = 4.0

		slide_velocity = slide_velocity.move_toward(
			Vector3.ZERO,
			friction * delta
		)

		slide_velocity.y = 0.0
		slide_velocity = slide_velocity.limit_length(SLIDE_MAX_SPEED)

	velocity.x = slide_velocity.x
	velocity.z = slide_velocity.z
	


func update_grapple_target() -> void:
	grapple_ray.force_raycast_update()

	grapple_target_available = false

	if grapple_ray.is_colliding():
		var hit_point := grapple_ray.get_collision_point()
		var distance := camera_3d.global_position.distance_to(hit_point)

		if distance <= GRAPPLE_RANGE:
			grapple_target_available = true
			grapple_target_point = hit_point

	if grapple_cooldown_timer > 0:
		crosshair_dot.color = CROSSHAIR_COOLDOWN
	elif grapple_target_available:
		crosshair_dot.color = CROSSHAIR_TARGET_COLOR
	else:
		crosshair_dot.color = CROSSHAIR_DEFAULT_COLOR
		
func start_grapple() -> void:
	if grapple_cooldown_timer > 0.0:
		return
	
	if not grapple_target_available:
		return

	grapple_point = grapple_target_point
	is_grappling = true

	# Отключаем конфликтующие механики
	is_sliding = false
	is_wall_running = false
	dash_timer = 0.0
	jump_can_be_cut = false
	grapple_stuck_time = 0.0

	#print("Grapple started: ", grapple_point)
	
func update_grapple(delta: float) -> void:
	var to_target := grapple_point - global_position
	var distance := to_target.length()

	if distance <= GRAPPLE_STOP_DISTANCE:
		stop_grapple()
		return

	var grapple_direction := to_target.normalized()
	var target_velocity := grapple_direction * GRAPPLE_SPEED

	velocity = velocity.move_toward(
		target_velocity,
		GRAPPLE_ACCELERATION * delta
	)
	
func stop_grapple() -> void:
	if not is_grappling:
		return

	is_grappling = false
	grapple_cooldown_timer = GRAPPLE_COOLDOWN
	grapple_stuck_time = 0.0



func update_cooldown_hud() -> void:
	# DASH
	var dash_ready := dash_count > 0 and dash_timer <= 0.0

	if dash_ready:
		dash_bar.value = 100.0
		dash_label.text = "DASH  |  READY"
	else:
		var dash_remaining = max(dash_cooldown_timer, 0.0)
		dash_bar.value = clampf(
			(1.0 - dash_remaining / dash_cooldown) * 100.0,
			0.0,
			100.0
		)
		dash_label.text = "DASH  |  %.1fs" % dash_remaining

	# GRAPPLE
	if is_grappling:
		grapple_bar.value = 0.0
		grapple_label.text = "GRAPPLE  |  ACTIVE"
	elif grapple_cooldown_timer > 0.0:
		grapple_bar.value = clampf(
			(1.0 - grapple_cooldown_timer / GRAPPLE_COOLDOWN) * 100.0,
			0.0,
			100.0
		)
		grapple_label.text = "GRAPPLE  |  %.1fs" % grapple_cooldown_timer
	else:
		grapple_bar.value = 100.0
		grapple_label.text = "GRAPPLE  |  READY"
