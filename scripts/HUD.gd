extends Control
class_name HUD

# ─── Nodos del HUD ───────────────────────────────────────────────────────────
@onready var player_label:    Label       = $HudPanel/HudMargin/HudVBox/PlayerCard/PlayerMargin/PlayerVBox/PlayerName
@onready var score_label:     Label       = $HudPanel/HudMargin/HudVBox/ScoreCard/ScoreMargin/ScoreVBox/Score
@onready var pollution_label: Label       = $HudPanel/HudMargin/HudVBox/PollutionCard/PollutionMargin/PollutionVBox/Pollution
@onready var pollution_bar:   ProgressBar = $HudPanel/HudMargin/HudVBox/PollutionCard/PollutionMargin/PollutionVBox/PollutionBar
@onready var timer_label:     Label       = $HudPanel/HudMargin/HudVBox/TimeCard/TimeMargin/TimeVBox/Time
@onready var mult_label:      Label       = $HudPanel/HudMargin/HudVBox/MultCard/MultMargin/MultVBox/Mult
@onready var mult_card:       Panel       = $HudPanel/HudMargin/HudVBox/MultCard
@onready var time_card:       Panel       = $HudPanel/HudMargin/HudVBox/TimeCard

# Contador de basura (opcional: requiere agregar TrashCard en la escena)
# Ver instrucciones al final de este archivo.
var trash_label: Label = null

# ─── Tweens internos ─────────────────────────────────────────────────────────
var _score_tween:     Tween
var _mult_tween:      Tween
var _poll_tween:      Tween

# Color base del timer (lo restauramos cuando el tiempo es normal)
const TIMER_COLOR_NORMAL := Color(0.815, 0.969, 1.0, 1.0)
const TIMER_COLOR_WARN   := Color(1.0,  0.85,  0.2, 1.0)
const TIMER_COLOR_DANGER := Color(1.0,  0.3,   0.3, 1.0)

# ─── Ready ───────────────────────────────────────────────────────────────────
func _ready() -> void:
	# Nodo de basura: sólo se conecta si fue agregado en la escena
	trash_label = get_node_or_null(
		"HudPanel/HudMargin/HudVBox/TrashCard/TrashMargin/TrashVBox/Trash"
	)

# ─── API pública ─────────────────────────────────────────────────────────────

func set_player_name(name: String) -> void:
	var n: String = name.strip_edges()
	player_label.text = n if n != "" else "Invitado"


func set_score(v: int) -> void:
	var new_text := "%04d" % v
	if score_label.text == new_text:
		return                        # Sin cambio → sin animación
	score_label.text = new_text
	_bump_scale(score_label)


func set_pollution(v: float) -> void:
	var val := clampf(v, 0.0, 100.0)
	pollution_label.text = "%d%%" % int(val)

	# Barra con transición suave
	if _poll_tween != null and _poll_tween.is_running():
		_poll_tween.kill()
	_poll_tween = create_tween()
	_poll_tween.tween_property(pollution_bar, "value", val, 0.35).set_ease(Tween.EASE_OUT)

	# Tonalidad según nivel
	var tone := Color(0.36, 0.95, 0.67)   # verde
	if val >= 70.0:
		tone = Color(1.0, 0.48, 0.36)     # rojo
	elif val >= 40.0:
		tone = Color(1.0, 0.84, 0.35)     # amarillo

	pollution_label.modulate = tone
	pollution_bar.modulate   = tone


func set_time_left(v: float) -> void:
	var total  := maxi(int(round(v)), 0)
	var mins   := int(total / 60)
	var secs   := int(total % 60)
	timer_label.text = "%02d:%02d" % [mins, secs]

	# ── Colores de alerta ──
	if v <= 10.0:
		# Parpadeo rápido en los últimos 10 s
		var blink := fmod(v, 1.0) < 0.5
		timer_label.modulate = TIMER_COLOR_DANGER if blink else Color(1.0, 0.6, 0.6)
		time_card.modulate   = Color(1.0, 0.55, 0.55, 0.22) if blink else Color(1.0, 1.0, 1.0, 1.0)
	elif v <= 30.0:
		timer_label.modulate = TIMER_COLOR_DANGER
		time_card.modulate   = Color(1.0, 1.0, 1.0, 1.0)
	elif v <= 60.0:
		timer_label.modulate = TIMER_COLOR_WARN
		time_card.modulate   = Color(1.0, 1.0, 1.0, 1.0)
	else:
		timer_label.modulate = TIMER_COLOR_NORMAL
		time_card.modulate   = Color(1.0, 1.0, 1.0, 1.0)


func set_multiplier(active: bool, seconds_left: float) -> void:
	if active:
		mult_label.text     = "ACTIVO · %ds" % maxi(int(seconds_left), 0)
		mult_label.modulate = Color(1.0, 0.91, 0.36)
		_start_mult_pulse()
	else:
		mult_label.text     = "EN ESPERA"
		mult_label.modulate = Color(0.96, 0.99, 1.0, 0.86)
		_stop_mult_pulse()


func set_trash(v: int) -> void:
	if trash_label != null:
		trash_label.text = "🗑 %d" % v


# ─── Animaciones privadas ─────────────────────────────────────────────────────

## Pequeño rebote de escala al cambiar un valor
func _bump_scale(node: Control) -> void:
	if _score_tween != null and _score_tween.is_running():
		_score_tween.kill()
		node.scale = Vector2.ONE          # Resetear si se interrumpe
	_score_tween = create_tween()
	_score_tween.tween_property(node, "scale", Vector2(1.22, 1.22), 0.07)
	_score_tween.tween_property(node, "scale", Vector2(1.0,  1.0),  0.13)


## Pulso de opacidad en la MultCard mientras el x2 está activo
func _start_mult_pulse() -> void:
	if _mult_tween != null and _mult_tween.is_running():
		return   # Ya está corriendo, no reiniciar
	_mult_tween = create_tween().set_loops()
	_mult_tween.tween_property(mult_card, "modulate:a", 0.65, 0.55)
	_mult_tween.tween_property(mult_card, "modulate:a", 1.0,  0.45)


func _stop_mult_pulse() -> void:
	if _mult_tween != null:
		_mult_tween.kill()
	mult_card.modulate.a = 1.0


# =============================================================================
# INSTRUCCIONES: cómo agregar la TrashCard al HUD en Godot
# =============================================================================
# En Main.tscn, dentro de UI/HUD/HudPanel/HudMargin/HudVBox
# (después del nodo MultCard), agregar:
#
#   [Panel] TrashCard    custom_minimum_size=(120,68)
#     [MarginContainer] TrashMargin   (offsets: L=10 T=8 R=-10 B=-8)
#       [VBoxContainer] TrashVBox     (separation=1)
#         [Label] TrashTitle   text="BASURA"  font_size=11  color=FFDE7C
#         [Label] Trash        text="0"       font_size=26  color=blanco
#
# Y en Main.gd → _refresh_hud() añadir:
#   hud.set_trash(trash_collected)
# =============================================================================
