extends CharacterBody2D
class_name FishEntity

@export var speed: float = 220.0

# Nueva temática: "pescar basura".
# kind puede ser:
# - trash   (basura común)
# - recycle (basura reciclable / bonus)
# - hazard  (basura peligrosa)
#
# trash_variant define el tipo visual:
# bottle | can | bag | tire | net | battery
var kind: String = "trash"
var subject_id: String = "" # ENG/MATH/SCI/HIST (se usa para preguntas)
@export var trash_variant: String = "" # si está vacío, se elige al azar

@onready var label: Label = $Label
@onready var sprite: Sprite2D = $Sprite2D

const TRASH_TEXTURES: Dictionary[String, String] = {
	"bottle": "res://assets/sprites/trash/bottle.png",
	"can": "res://assets/sprites/trash/can.png",
	"bag": "res://assets/sprites/trash/bag.png",
	"tire": "res://assets/sprites/trash/Llanta.png",
	"net": "res://assets/sprites/trash/red.png",
	"battery": "res://assets/sprites/trash/Colillas.png"
}

const TRASH_SCALES: Dictionary[String, Vector2] = {
	"bottle": Vector2(1.2, 1.2),
	"can": Vector2(1.2, 1.2),
	"bag": Vector2(1.2, 1.2),
	"tire": Vector2(1.5, 1.5),
	"net": Vector2(1.6, 1.6),
	"battery": Vector2(1.5, 1.5)
}

const VARIANTS_COMMON: Array[String] = ["bottle", "can", "bag", "tire", "net"]
const VARIANTS_RECYCLE: Array[String] = ["bottle", "can"]
const VARIANTS_HAZARD: Array[String] = ["battery"]


func _ready():
	_apply_visuals()


func _physics_process(_dt):
	velocity = Vector2(-speed, 0)
	move_and_slide()
	if global_position.x < -200:
		queue_free()


func _pick_variant_for_kind() -> String:
	var pool: Array[String]
	match kind:
		"recycle":
			pool = VARIANTS_RECYCLE
		"hazard":
			pool = VARIANTS_HAZARD
		_:
			pool = VARIANTS_COMMON

	if pool.is_empty():
		return "bottle"
	return pool[randi() % pool.size()]


func _apply_visuals():
	# Texto solo para debug (apágalo si no lo necesitas)
	label.visible = false

	if trash_variant.strip_edges() == "":
		trash_variant = _pick_variant_for_kind()

	var tex_path: String = TRASH_TEXTURES.get(trash_variant, "") as String
	var scale_value: Vector2 = TRASH_SCALES.get(trash_variant, Vector2(0.20, 0.20)) as Vector2


	# (Opcional) etiqueta interna por tipo
	match kind:
		"recycle":
			label.text = "RECICLAJE"
		"hazard":
			label.text = "PELIGRO"
		_:
			label.text = "BASURA"

	# Cargar textura
	if tex_path != "" and ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	else:
		sprite.texture = null

	sprite.scale = scale_value


func get_width() -> float:
	if sprite.texture:
		return sprite.texture.get_size().x * sprite.scale.x
	return 100.0
