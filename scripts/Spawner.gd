extends Node
class_name Spawner

@export var fish_scene: PackedScene
@export var entities_path: NodePath
@export var spawn_y: float = 320.0
@export var spawn_x: float = 1400.0
# Distancia mínima aproximada entre basuras (en píxeles).
# Subida para que los objetos se vean más separados al moverse horizontalmente.
@export var min_gap_px: float = 320.0
@export var base_speed: float = 240.0

@onready var spawn_timer: Timer = $SpawnTimer

var rng := RandomNumberGenerator.new()
var pollution_ref: Callable
var subject_picker: Callable


func _ready():
	rng.randomize()

	# Calculamos el intervalo para respetar la distancia mínima
	var spawn_interval = min_gap_px / base_speed
	spawn_timer.wait_time = spawn_interval

	spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	spawn_timer.start()


func _on_spawn_timer_timeout():
	_spawn_at(spawn_x)


func _spawn_at(x_pos: float):
	if fish_scene == null:
		return

	var obj = fish_scene.instantiate()
	obj.global_position = Vector2(x_pos, spawn_y)
	obj.speed = base_speed

	# Tipo de basura
	var r = rng.randf()
	if r < 0.80:
		obj.kind = "trash"
	elif r < 0.95:
		obj.kind = "recycle"
	else:
		obj.kind = "hazard"

	# Todos traen pregunta
	if subject_picker != null:
		obj.subject_id = subject_picker.call()

	# Variante visual
	if obj.kind == "hazard":
		obj.trash_variant = "battery"
	elif obj.kind == "recycle":
		obj.trash_variant = ["bottle", "can"][rng.randi_range(0, 1)]
	else:
		var common: Array[String] = ["bottle", "can", "bag", "tire", "net"]
		obj.trash_variant = common[rng.randi_range(0, common.size() - 1)]

	get_node(entities_path).add_child(obj)
