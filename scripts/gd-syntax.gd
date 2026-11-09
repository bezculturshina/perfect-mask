extends CharacterBody3D

var text : String = 'lloo'

var k = 1
var s : float = 1

var is_ : bool = true

var items : Array = [5, 0.1, text, k, false, '123', [] ]

var b : Dictionary = {
	'apple' : 3, 
}

const a = 20


func say() -> float:
	print(k)
	return s
	
func _ready() -> void:
	while k <= 5:
		k += 1
		print(k)
		if k == 2:
			continue
