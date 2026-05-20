extends Control

@onready var nombre_input: LineEdit = $InputBox/NombreInput
@onready var btn_jugar: TextureButton = $BtnJugar
@onready var btn_salva_pez: TextureButton = $BtnSalvaPez
@onready var load_dialog: FileDialog = $LoadQuestionsDialog
@onready var info_dialog: AcceptDialog = $InfoDialog

const USER_QUESTIONS_PATH: String = "user://questions.json"

func _ready() -> void:
	_apply_lineedit_style()
	$BtnJugar.grab_focus()
	_prepare_questions_dialog()
	_restore_uploaded_questions_if_available()
	
	 # Conectar todos los botones automáticamente
	var botones = [
		$BtnJugar,
		$BtnSalvaPez,
		$BtnCargarPreguntas,
		$BtnEstadisticas
	]
	
	for btn in botones:
		btn.focus_entered.connect(_on_focus_entered.bind(btn))
		btn.focus_exited.connect(_on_focus_exited.bind(btn))

func _prepare_questions_dialog() -> void:
	load_dialog.title = "Cargar banco de preguntas (.json)"
	load_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	load_dialog.access = FileDialog.ACCESS_FILESYSTEM
	load_dialog.filters = PackedStringArray(["*.json ; Archivos JSON"])

func _restore_uploaded_questions_if_available() -> void:
	# Permite que el JSON cargado siga usándose si el jugador vuelve al menú.
	if FileAccess.file_exists(USER_QUESTIONS_PATH):
		Global.questions_path = USER_QUESTIONS_PATH

func _apply_lineedit_style() -> void:
	# Quitamos el fondo/borde del LineEdit para que se vea el arte del input.
	var empty := StyleBoxEmpty.new()
	nombre_input.add_theme_stylebox_override("normal", empty)
	nombre_input.add_theme_stylebox_override("focus", empty)
	nombre_input.add_theme_stylebox_override("read_only", empty)

	# Colores y tamaño (aproximación al diseño).
	nombre_input.add_theme_color_override("font_color", Color(0.13, 0.22, 0.25, 1))
	nombre_input.add_theme_color_override("font_placeholder_color", Color(0.50, 0.76, 0.86, 1))
	# Un poco más pequeño para que el texto quede siempre dentro del rectángulo.
	nombre_input.add_theme_font_size_override("font_size", 34)

	# Un poco de comodidad.
	nombre_input.caret_blink = true
	nombre_input.clear_button_enabled = true

func _on_btn_jugar_pressed() -> void:
	_start_game("res://scenes/Main.tscn")

func _on_btn_salva_pez_pressed() -> void:
	_start_game("res://scenes/SaveFish.tscn")

func _on_name_submitted(_text: String) -> void:
	#_start_game("res://scenes/Main.tscn")
	$BtnJugar.grab_focus()

func _start_game(scene_path: String) -> void:
	var nombre := nombre_input.text.strip_edges()
	if nombre.is_empty():
		_show_info("Falta tu nombre", "Escribe tu nombre para comenzar.")
		return

	Global.player_name = nombre
	get_tree().change_scene_to_file(scene_path)

func _on_btn_cargar_preguntas_pressed() -> void:
	load_dialog.popup_centered_ratio(0.85)

func _on_questions_file_selected(path: String) -> void:
	var json_text := _read_text_file(path)
	if json_text.strip_edges().is_empty():
		_show_info("Error", "No se pudo leer el archivo seleccionado o está vacío.")
		return

	var parsed: Variant = JSON.parse_string(json_text)
	var normalized: Dictionary = QuestionManager.normalize_questions(parsed)
	if normalized.is_empty():
		_show_info(
			"Archivo inválido",
			"El JSON no tiene preguntas válidas. Usa 'subjects' con 'questions', o una lista simple con prompt/question, choices/options y answer_index/answer."
		)
		return

	var out := FileAccess.open(USER_QUESTIONS_PATH, FileAccess.WRITE)
	if out == null:
		_show_info("Error", "No se pudo guardar el archivo en: " + USER_QUESTIONS_PATH)
		return
	out.store_string(JSON.stringify(normalized, "\t"))
	out.close()

	Global.questions_path = USER_QUESTIONS_PATH
	var count := _count_questions(normalized)
	_show_info("Preguntas cargadas", "Listo. Se cargaron %d preguntas y se usarán en la próxima partida." % count)

func _count_questions(bank: Dictionary) -> int:
	var total := 0
	for subj_v in bank.get("subjects", []):
		if typeof(subj_v) == TYPE_DICTIONARY:
			var subj: Dictionary = subj_v as Dictionary
			var qs: Array = subj.get("questions", [])
			total += qs.size()
	return total

func _read_text_file(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t

func _show_info(title: String, message: String) -> void:
	info_dialog.title = title
	info_dialog.dialog_text = message
	info_dialog.popup_centered()

func _on_btn_estadisticas_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Dashboard.tscn")

func _on_focus_entered(button):
	button.self_modulate = Color(1, 1, 0.7) # amarillito

func _on_focus_exited(button):
	button.self_modulate = Color(1, 1, 1)

func _unhandled_input(event):
	if nombre_input.has_focus():
		if event.is_action_pressed("ui_down"):
			nombre_input.release_focus()
			$BtnJugar.grab_focus()
