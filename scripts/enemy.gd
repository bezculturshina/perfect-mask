extends CharacterBody3D

@onready var vision_ray: RayCast3D = $VisionRay
@onready var nav: NavigationAgent3D = $NavigationAgent3D
#@onready var player: CharacterBody3D = $"../Player"
@onready var player: CharacterBody3D = get_tree().get_first_node_in_group("player")

const SPEED: float = 4

var is_moving: bool = false

func _physics_process(delta: float) -> void:
	
	#Color debug_shape_custom_color = Color(0, 0, 150, 2)
	
	#var player_pos = player.global_position
	
	if not is_instance_valid(player):
		return

	var player_pos = player.global_position
	#var target = player_pos
	var ray = vision_ray.to_local(player_pos)
	vision_ray.target_position = ray 
	vision_ray.force_raycast_update()
	
	#if vision_ray.is_colliding():
		#print(vision_ray.get_collider())
	
	
	if not is_on_floor():
		velocity += get_gravity() * delta

	if is_moving:
		look_at(Vector3(player.position.x, position.y, player.position.z))
		nav.target_position = player.position
		var direction := (nav.get_next_path_position() - position).normalized()
		
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)
	
	move_and_slide()

func _on_area_3d_area_entered(area: Area3D) -> void:
	if area.is_in_group('player'):
		is_moving = false
	
func _on_area_3d_area_exited(area: Area3D) -> void:
	if area.is_in_group('player'):
		is_moving = true
	
func _on_enemy_territory_area_entered(area: Area3D) -> void:
	#print("EnemyTerritory: area entered")
	#print("Обнаружен объект: ", area.name)
	#print("Принадлежит группе player: ", area.is_in_group("player"))
	if area.is_in_group('player'):
		is_moving = true

func _on_enemy_territory_area_exited(area: Area3D) -> void:
	#print("Игрок покинул территорию: ", area.name)
	#print("Принадлежит группе player: ", area.is_in_group("player"))
	if area.is_in_group('player'):
		is_moving = false
