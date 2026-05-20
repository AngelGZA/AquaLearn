extends Node2D

@onready var spawner = $Spawner
@onready var capture_zone = $CaptureZone
@onready var hud = $UI/HUD
@onready var qpanel = $UI/QuestionPanel
@onready var qmgr = $QuestionManager     
@onready var bg: Sprite2D = $Background

const AMBIENT_CLEAN: AudioStream = preload("res://assets/audio/ambient/ambient_clean.wav")
const AMBIENT_MILD: AudioStream = preload("res://assets/audio/ambient/ambient_mild.wav")
const AMBIENT_POLLUTED: AudioStream = preload("res://assets/audio/ambient/ambient_polluted.wav")
const AMBIENT_CRITICAL: AudioStream = preload("res://assets/audio/ambient/ambient_critical.wav")

var bg_textures := {
	0: preload("res://assets/sprites/Fondo_Limpio.png"),
	15: preload("res://assets/backgrounds/Fondo_15.png"),
	30: preload("res://assets/backgrounds/Fondo_30.png"),
	50: preload("res://assets/backgrounds/Fondo_50.png"),
	75: preload("res://assets/backgrounds/Fondi_75.png"),
	100: preload("res://assets/backgrounds/Fondo_100.png")
}

var _bg_level_current := -1
var _bg_tween: Tween
var _bg_is_transitioning := false

var ambient_streams := {
	0: AMBIENT_CLEAN,
	15: AMBIENT_MILD,
	30: AMBIENT_MILD,
	50: AMBIENT_POLLUTED,
	75: AMBIENT_CRITICAL,
	100: AMBIENT_CRITICAL
}

var _ambient_player: AudioStreamPlayer
var _ambient_level_current := -1
var score := 0
var pollution := 50.0
var session_time_left := 180.0
var x2_active := false
var x2_time_left := 0.0
var trash_collected := 0

var _pending_kind: String = ""
var _pending_subject_id: String = ""

# Estadísticas por materia en la sesión actual
var subject_stats: Dictionary = {}

var total_questions := 0.0
var correct_answers := 0.0 

func _ready():
	# Reset de estadísticas de sesión
	subject_stats.clear()
	_pending_subject_id = ""
	Global.subject_stats = {}
	Global.total_questions = 0
	Global.correct_answers = 0
	Global.trash_collected = 0
	Global.session_time_left = 0.0
	Global.last_main_outcome = ""

	# Cargar preguntas:
	# - Por defecto: res://data/questions.json
	# - Si el usuario cargó un JSON desde el menú, se guarda en user://questions.json
	#   y Global.questions_path apunta a esa ruta.
	var qpath: String = Global.questions_path if Global.questions_path != "" else QuestionManager.DEFAULT_QUESTIONS_PATH
	if not FileAccess.file_exists(qpath):
		qpath = QuestionManager.DEFAULT_QUESTIONS_PATH
	var questions_loaded: bool = qmgr.load_questions(qpath)
	if not questions_loaded and qpath != QuestionManager.DEFAULT_QUESTIONS_PATH:
		Global.questions_path = QuestionManager.DEFAULT_QUESTIONS_PATH
		qmgr.load_questions(QuestionManager.DEFAULT_QUESTIONS_PATH)

	spawner.entities_path = $"Entities".get_path()
	spawner.fish_scene = preload("res://scenes/Fish.tscn")
	spawner.subject_picker = func(): return qmgr.get_random_subject_id()

	qpanel.visible = false
	qpanel.answered.connect(_on_question_answered)
	# Mostrar nombre del jugador en el HUD
	if hud.has_method("set_player_name"):
		hud.set_player_name(Global.player_name)

	_setup_audio()
	_refresh_hud()
	hud.set_trash(trash_collected)
	bg.modulate.a = 1.0
	_update_environment_audio(true)
	_update_background()
	
func _process(dt):
	session_time_left -= dt

	if pollution >= 100.0:
		_game_over(false)
		return

	if session_time_left <= 0.0:
		_game_over(true)
		return

	# Multiplicador
	if x2_active:
		x2_time_left -= dt
		if x2_time_left <= 0:
			x2_active = false

	# Barra cambia de color si hay algo en zona
	var bar = $CaptureZone/ColorRect
	var bodies = capture_zone.get_overlapping_bodies()
	if bodies.size() > 0:
		bar.color = Color(0, 1, 0, 0.25) # verde
	else:
		bar.color = Color(1, 1, 0, 0.25) # amarillo

	_update_environment_audio()
	_update_background()
	_refresh_hud()


func _unhandled_input(event):
	if qpanel.visible:
		return

	if event.is_action_pressed("fish"):
		var target = _get_capture_target()
		if target:
			_handle_capture(target)

func _get_capture_target():
	var bodies = capture_zone.get_overlapping_bodies()
	if bodies.is_empty():
		return null

	var center_x = capture_zone.global_position.x
	bodies.sort_custom(func(a, b):
		return abs(a.global_position.x - center_x) < abs(b.global_position.x - center_x)
	)
	return bodies[0]

func _handle_capture(obj):
	obj.queue_free()

	# Nueva temática: al pescar basura, siempre sale una pregunta.
	# Según el tipo de basura cambia la dificultad y recompensas.
	_pending_kind = obj.kind
	match obj.kind:
		"trash":
			_ask_question(obj.subject_id, 1, 2)
		"recycle":
			_ask_question(obj.subject_id, 2, 3)
		"hazard":
			_ask_question(obj.subject_id, 3, 4)
		_:
			_ask_question(obj.subject_id, 1, 2)

func _ask_question(subject_id, min_d, max_d):
	var q = qmgr.get_question(subject_id, min_d, max_d)
	if q.is_empty():
		return

	# Estadísticas por materia
	if not subject_stats.has(subject_id):
		subject_stats[subject_id] = {"total": 0, "correct": 0}
	subject_stats[subject_id]["total"] += 1
	# Guardamos la materia pendiente para contabilizar aciertos.
	_pending_subject_id = subject_id

	total_questions += 1 
	# En algunos proyectos se tratan los warnings como errores.
	# qmgr.get_subject_name() puede devolver Variant (sin tipado), así que tipamos explícitamente.
	var subj_name: String = str(qmgr.get_subject_name(subject_id))
	qpanel.open_question(q, 10, subj_name)

func _on_question_answered(correct):
	qpanel.close_panel()
	var base_points := 10
	var poll_delta := 6.0
	var wrong_poll_delta := 8.0

	match _pending_kind:
		"recycle":
			base_points = 15
			poll_delta = 9.0
			wrong_poll_delta = 10.0
		"hazard":
			base_points = 20
			poll_delta = 12.0
			wrong_poll_delta = 15.0
		_:
			pass

	if correct:
		correct_answers += 1 
		if _pending_subject_id != "" and subject_stats.has(_pending_subject_id):
			subject_stats[_pending_subject_id]["correct"] += 1
		var earned = base_points
		if x2_active:
			earned *= 2
		score += earned
		trash_collected += 1
		pollution = maxf(pollution - poll_delta, 0.0)

		# Bonus: reciclar activa x2 por un rato
		if _pending_kind == "recycle":
			x2_active = true
			x2_time_left = 15.0
	else:
		pollution = minf(pollution + wrong_poll_delta, 100.0)

	_pending_kind = ""
	_pending_subject_id = ""

func _refresh_hud():
	hud.set_score(score)
	hud.set_pollution(pollution)
	hud.set_time_left(session_time_left)
	hud.set_multiplier(x2_active, x2_time_left)

func _setup_audio() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	_ambient_player.bus = "Master"
	_ambient_player.volume_db = -15.0
	_ambient_player.finished.connect(_on_ambient_finished)
	add_child(_ambient_player)


func _on_ambient_finished() -> void:
	if _ambient_player != null and _ambient_player.stream != null and is_inside_tree():
		_ambient_player.play()


func _update_environment_audio(force: bool = false) -> void:
	if _ambient_player == null:
		return

	var level: int = _get_bg_level(pollution)
	if not force and level == _ambient_level_current:
		return

	_ambient_level_current = level
	if not ambient_streams.has(level):
		return

	var next_stream: AudioStream = ambient_streams[level]
	if next_stream == null:
		return

	if _ambient_player.playing and _ambient_player.stream == next_stream:
		return

	_ambient_player.stop()
	_ambient_player.stream = next_stream
	_ambient_player.play()
	
func _get_bg_level(p: float) -> int:
	if p >= 100.0:
		return 100
	elif p >= 75.0:
		return 75
	elif p >= 50.0:
		return 50
	elif p >= 30.0:
		return 30
	elif p >= 15.0:
		return 15
	else:
		return 0

func _update_background():
	if _bg_is_transitioning:
		return

	var level = _get_bg_level(pollution)
	if level == _bg_level_current:
		return

	_bg_level_current = level
	if not bg_textures.has(level):
		return

	_bg_is_transitioning = true

	# Si ya hay tween previo, lo matamos
	if _bg_tween != null and _bg_tween.is_running():
		_bg_tween.kill()

	_bg_tween = create_tween()

	# 1) Fade out
	_bg_tween.tween_property(bg, "modulate:a", 0.0, 0.18)

	# 2) Cambiar textura en medio
	_bg_tween.tween_callback(func():
		bg.texture = bg_textures[level]
	)

	# 3) Fade in
	_bg_tween.tween_property(bg, "modulate:a", 1.0, 0.18)

	# 4) Liberar transición
	_bg_tween.tween_callback(func():
		_bg_is_transitioning = false
	)

func _game_over(won: bool) -> void:
	get_tree().paused = false
	Global.last_main_outcome = "win" if won else "lose"
	
	Global.score = score
	Global.contaminacion_final = pollution
	Global.subject_stats = subject_stats
	Global.total_questions = int(total_questions)
	Global.correct_answers = int(correct_answers)
	Global.trash_collected = trash_collected
	Global.session_time_left = session_time_left
	
	if total_questions > 0:
		Global.desempeno_final = int((correct_answers / total_questions) * 100)
	else:
		Global.desempeno_final = 0

	# Guardar estadísticas en la “base de datos” local (JSON en user://)
	Global.record_main_game_result()
	
	get_tree().change_scene_to_file("res://scenes/Results.tscn")

func _on_pausa_btn_pressed() -> void:
	get_tree().paused = !get_tree().paused
	$UI/QuestionPanel/Panel/FactPanel.visible = get_tree().paused

func _on_continue_button_pressed() -> void:
	get_tree().paused = false
	$UI/QuestionPanel/Panel/FactPanel.visible = false
