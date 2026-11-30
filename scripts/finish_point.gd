extends Area3D

@onready var win_label: Label = $CanvasLayer/WinLabel
@onready var timer: Timer = $Timer

var level_completed: bool = false


func _ready() -> void:
	win_label.hide()

	body_entered.connect(_on_body_entered)
	timer.timeout.connect(_on_timer_timeout)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	if level_completed:
		return

	level_completed = true

	win_label.show()
	timer.start()


func _on_timer_timeout() -> void:
	win_label.hide()
