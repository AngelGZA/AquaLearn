extends Control

const SFX_WIN: AudioStream = preload("res://assets/audio/sfx/sfx_win.wav")
const SFX_LOSE: AudioStream = preload("res://assets/audio/sfx/sfx_lose.wav")

@onready var title_label: Label = $Subtitle

@onready var percent_label: Label = $ScrollContent/Margin/VBox/TopRow/Left/Badge/Percent
@onready var progress_msg: Label = $ScrollContent/Margin/VBox/TopRow/Left/ProgressMsg

@onready var objectives_list: VBoxContainer = $Right/ObjectivesList
@onready var objective_row_template: HBoxContainer = $Right/ObjectivesList/ObjectiveRowTemplate

@onready var score_text: Label = $ScoreText
@onready var trash_text: Label = $TrashText
@onready var history_text: Label = $HistoryText

@onready var pollution_bar: TextureProgressBar = $ScrollContent/Margin/VBox/PollutionBar
@onready var fish_marker: TextureRect = $FishMarker
@onready var pollution_label: Label = $ScrollContent/Margin/VBox/PollutionLabel

@onready var BtnReintentar: TextureButton = $BtnReintentar
@onready var BtnContinuar: TextureButton = $BtnContinuar

var _sfx_player: AudioStreamPlayer

func _ready() -> void:
	_setup_audio()
	_apply_texts()
	_populate_objectives()
  
	# Esperamos 1 frame para que el UI tenga tamaños reales.
	await get_tree().process_frame
	_update_pollution(Global.contaminacion_final)
	
	# Lista de botones (ajústala a los tuyos)
	var botones = [
		$BtnReintentar,
		$BtnContinuar
	]
	
	for btn in botones:
		btn.focus_entered.connect(_on_focus_entered.bind(btn))
		btn.focus_exited.connect(_on_focus_exited.bind(btn))
			
	# Foco inicial
	$BtnReintentar.grab_focus()
	_play_outcome_sound()

func _on_focus_entered(button):
	button.self_modulate = Color(1.1, 1.05, 0.8)

func _on_focus_exited(button):
	button.self_modulate = Color(1, 1, 1)

func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "ResultsSfxPlayer"
	_sfx_player.bus = "Master"
	_sfx_player.volume_db = -4.0
	add_child(_sfx_player)


func _play_outcome_sound() -> void:
	if _sfx_player == null:
		return

	match Global.last_main_outcome:
		"win":
			_sfx_player.stream = SFX_WIN
			_sfx_player.play()
		"lose":
			_sfx_player.stream = SFX_LOSE
			_sfx_player.play()
		_:
			pass


func _apply_texts() -> void:
	var name := Global.player_name.strip_edges()
	if name != "":
		title_label.text = "Resumen de la misión, %s" % name
	else:
		title_label.text = "Resumen de la misión"

	# Porcentaje de desempeño
	# (Usamos clampi/clampf para evitar warnings de Variant cuando el proyecto trata warnings como errores)
	var p: int = clampi(int(Global.desempeno_final), 0, 100)
	percent_label.text = "%d%%" % p

	# Mensaje según desempeño
	if p >= 85:
		progress_msg.text = "¡Excelente trabajo!"
	elif p >= 60:
		progress_msg.text = "¡Buen trabajo!"
	elif p >= 35:
		progress_msg.text = "¡Sigue practicando!"
	else:
		progress_msg.text = "¡Tú puedes mejorar!"

	# Recompensas
	score_text.text = "Puntos: %d" % int(Global.score)
	trash_text.text = "Basura: %d" % int(Global.trash_collected)

	# Estadísticas guardadas (DB)
	var pname: String = Global.player_name.strip_edges()
	if pname == "":
		pname = "Invitado"

	var db: Dictionary = Global.load_players_db()
	var players_v: Variant = db.get("players", {})
	if typeof(players_v) == TYPE_DICTIONARY:
		var players: Dictionary = players_v as Dictionary
		if players.has(pname) and typeof(players[pname]) == TYPE_DICTIONARY:
			var rec: Dictionary = players[pname] as Dictionary
			var main_v: Variant = rec.get("main", {})
			if typeof(main_v) == TYPE_DICTIONARY:
				var main: Dictionary = main_v as Dictionary
				var games: int = int(main.get("games", 0))
				var best_score: int = int(main.get("best_score", 0))
				var best_acc: int = int(round(float(main.get("best_accuracy", 0.0))))
				history_text.text = "Historial: %d partidas | Mejor puntaje: %d | Mejor precisión: %d%%" % [
					games,
					best_score,
					best_acc
				]
			else:
				history_text.text = ""
		else:
			history_text.text = ""
	else:
		history_text.text = ""


func _load_subject_names() -> Dictionary:
	# Intentamos leer el JSON que se usó en la partida para sacar los nombres.
	var qpath: String = Global.questions_path if Global.questions_path != "" else "res://data/questions.json"
	if not FileAccess.file_exists(qpath):
		qpath = "res://data/questions.json"

	var f := FileAccess.open(qpath, FileAccess.READ)
	if f == null:
		return {}

	var parsed = JSON.parse_string(f.get_as_text())
	f.close()

	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var names: Dictionary = {}
	for subj in parsed.get("subjects", []):
		var sid := str(subj.get("id", ""))
		if sid == "":
			continue
		names[sid] = str(subj.get("name", sid))
	return names


func _populate_objectives() -> void:
	# Limpiar rows previas (manteniendo el template)
	for c in objectives_list.get_children():
		if c == objective_row_template:
			continue
		c.queue_free()

	var stats: Dictionary = Global.subject_stats
	var names := _load_subject_names()

	if stats.is_empty():
		var row: HBoxContainer = objective_row_template.duplicate() as HBoxContainer
		row.visible = true
		(row.get_node("Check") as Label).text = "•"
		(row.get_node("ObjName") as Label).text = "No se respondieron preguntas"
		(row.get_node("ObjCount") as Label).text = ""
		objectives_list.add_child(row)
		return

	var ids: Array = stats.keys()
	# Ordenar por nombre (si existe), si no por id
	ids.sort_custom(func(a, b):
		var na := str(names.get(a, a))
		var nb := str(names.get(b, b))
		return na.naturalnocasecmp_to(nb) < 0
	)

	for sid in ids:
		var st: Dictionary = stats.get(sid, {})
		var total := int(st.get("total", 0))
		var correct := int(st.get("correct", 0))

		var row: HBoxContainer = objective_row_template.duplicate() as HBoxContainer
		row.visible = true

		var check := row.get_node("Check") as Label
		var name_label := row.get_node("ObjName") as Label
		var count_label := row.get_node("ObjCount") as Label

		name_label.text = str(names.get(sid, sid))
		count_label.text = "%d/%d" % [correct, total]

		# Check verde si tuvo al menos 1 acierto; si no, punto gris
		if correct > 0:
			check.text = "✓"
			check.add_theme_color_override("font_color", Color(0.2, 0.8, 0.35, 1))
		else:
			check.text = "•"
			check.add_theme_color_override("font_color", Color(0.45, 0.45, 0.45, 1))

		objectives_list.add_child(row)


func _update_pollution(value: float) -> void:
	pollution_bar.min_value = 0
	pollution_bar.max_value = 100
	pollution_bar.value = clampf(value, 0.0, 100.0)

	var level: String = _pollution_level_text(value)
	pollution_label.text = "Contaminación final: %d%% (%s)" % [int(value), level]

	# Posicionar el marcador (pez) según el %
	var bar_w: float = pollution_bar.size.x
	var pct: float = clampf(value / 100.0, 0.0, 1.0)
	fish_marker.position.x = pct * maxf(bar_w - fish_marker.size.x, 0.0)


func _pollution_level_text(value: float) -> String:
	if value <= 25:
		return "Bajo"
	elif value <= 50:
		return "Medio"
	elif value <= 75:
		return "Alto"
	else:
		return "Crítico"


func _on_btn_continuar_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _on_btn_reintentar_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
