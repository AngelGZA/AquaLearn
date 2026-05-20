extends Control

# Mini-juego: "Salva al pez".
# Ahora mezcla secuencias de peces, basura, figuras y números para que no sea repetitivo.

enum Dir { RIGHT, UP, LEFT, DOWN }
enum PatternType { FISH_DIRECTION, FISH_COLOR, FISH_BOTH, NUMBER_ADD, NUMBER_ALTERNATE, NUMBER_MULTIPLY, SHAPE_PATTERN, TRASH_PATTERN }

const AMBIENT_STREAM: AudioStream = preload("res://assets/audio/ambient/ambient_clean.wav")
const SFX_CORRECT: AudioStream = preload("res://assets/audio/sfx/sfx_correct.wav")
const SFX_WRONG: AudioStream = preload("res://assets/audio/sfx/sfx_wrong.wav")
const SFX_WIN: AudioStream = preload("res://assets/audio/sfx/sfx_win.wav")
const SFX_LOSE: AudioStream = preload("res://assets/audio/sfx/sfx_lose.wav")

@onready var hud_name: Label = $HUD/Margin/VBox/Player
@onready var hud_score: Label = $HUD/Margin/VBox/Score
@onready var hud_lives: Label = $HUD/Margin/VBox/Lives

@onready var seq_icons: Array[TextureRect] = [
	$Margin/VBox/Sequence/Slot0/Icon as TextureRect,
	$Margin/VBox/Sequence/Slot1/Icon as TextureRect,
	$Margin/VBox/Sequence/Slot2/Icon as TextureRect,
	$Margin/VBox/Sequence/Slot3/Icon as TextureRect,
	$Margin/VBox/Sequence/Slot4/Icon as TextureRect,
	$Margin/VBox/Sequence/Slot5/Icon as TextureRect,
]
@onready var seq_qmark: Label = $Margin/VBox/Sequence/Slot5/QuestionMark

@onready var option_buttons: Array[Button] = [
	$Margin/VBox/Options/Opt0 as Button,
	$Margin/VBox/Options/Opt1 as Button,
	$Margin/VBox/Options/Opt2 as Button,
	$Margin/VBox/Options/Opt3 as Button,
]
@onready var option_icons: Array[TextureRect] = [
	$Margin/VBox/Options/Opt0/Center/Icon as TextureRect,
	$Margin/VBox/Options/Opt1/Center/Icon as TextureRect,
	$Margin/VBox/Options/Opt2/Center/Icon as TextureRect,
	$Margin/VBox/Options/Opt3/Center/Icon as TextureRect,
]

@onready var feedback_label: Label = $Margin/VBox/Feedback

@onready var end_overlay: Control = $EndOverlay
@onready var end_title: Label = $EndOverlay/Panel/Margin/VBox/EndTitle
@onready var end_score: Label = $EndOverlay/Panel/Margin/VBox/EndScore
@onready var btn_retry: Button = $EndOverlay/Panel/Margin/VBox/Buttons/BtnRetry
@onready var btn_menu: Button = $EndOverlay/Panel/Margin/VBox/Buttons/BtnMenu

var selected_index: int = 0
var end_selected := 0

var FISH_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/Pez_azul.png"),
	preload("res://assets/sprites/Pez_morado.png"),
	preload("res://assets/sprites/Pez_rojo.png"),
	preload("res://assets/sprites/Pez_verde.png"),
]
const FISH_GOLD: Texture2D = preload("res://assets/sprites/Pez_dorado.png")
const SHARK: Texture2D = preload("res://assets/sprites/Tiburon.png")

var TRASH_TEXTURES: Array[Texture2D] = [
	preload("res://assets/sprites/trash/bottle.png"),
	preload("res://assets/sprites/trash/can.png"),
	preload("res://assets/sprites/trash/bag.png"),
	preload("res://assets/sprites/trash/Llanta.png"),
	preload("res://assets/sprites/trash/trash_net.png"),
	preload("res://assets/sprites/trash/trash_battery.png"),
]

var SHAPE_LABELS: Array[String] = ["●", "▲", "■", "◆", "★", "✚"]

var gold_unlocked: bool = false
var shark_unlocked: bool = false

var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var lives: int = 3
var score: int = 0
var round_index: int = 0

var _correct_answer: Dictionary = {}
var _option_answers: Array = []
var _current_pattern_type: int = PatternType.FISH_DIRECTION
var _last_pattern_type: int = -1

var _seq_texts: Array[Label] = []
var _option_texts: Array[Label] = []

var _ambient_player: AudioStreamPlayer
var _sfx_player: AudioStreamPlayer

func _ready() -> void:
	rng.randomize()
	_setup_audio()
	end_overlay.visible = false

	hud_name.text = "Jugador: %s" % _safe_player_name()

	for i: int in range(option_buttons.size()):
		var b: Button = option_buttons[i]
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(_on_option_pressed.bind(i))

	btn_retry.pressed.connect(_restart)
	btn_menu.pressed.connect(_go_menu)

	await get_tree().process_frame
	for tr in seq_icons:
		tr.pivot_offset = tr.size / 2.0
	for tr2 in option_icons:
		tr2.pivot_offset = tr2.size / 2.0

	_ensure_text_labels()
	_update_hud()
	_new_round()
	
	btn_retry.focus_mode = Control.FOCUS_ALL
	btn_menu.focus_mode = Control.FOCUS_ALL

func _ensure_text_labels() -> void:
	_seq_texts.clear()
	_option_texts.clear()

	for i in range(seq_icons.size()):
		_seq_texts.append(_get_or_create_item_label(seq_icons[i], "ItemText"))

	for i in range(option_icons.size()):
		_option_texts.append(_get_or_create_item_label(option_icons[i], "ItemText"))

func _get_or_create_item_label(parent: Control, label_name: String) -> Label:
	var existing := parent.get_node_or_null(label_name)
	if existing != null and existing is Label:
		return existing as Label

	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 36)
	label.add_theme_color_override("font_color", Color(0.05, 0.18, 0.22, 1.0))
	label.add_theme_color_override("font_outline_color", Color.WHITE)
	label.add_theme_constant_override("outline_size", 4)
	parent.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return label

func _get_pattern_type() -> int:
	# Las primeras rondas enseñan la mecánica; luego se mezclan secuencias nuevas.
	if round_index <= 3:
		return PatternType.FISH_DIRECTION
	elif round_index <= 6:
		return PatternType.FISH_COLOR
	elif round_index <= 9:
		return PatternType.NUMBER_ADD

	var pool: Array[int] = [
		PatternType.FISH_DIRECTION,
		PatternType.FISH_COLOR,
		PatternType.FISH_BOTH,
		PatternType.NUMBER_ADD,
		PatternType.NUMBER_ALTERNATE,
		PatternType.NUMBER_MULTIPLY,
		PatternType.SHAPE_PATTERN,
		PatternType.TRASH_PATTERN,
	]

	var picked: int = pool[rng.randi_range(0, pool.size() - 1)]
	var guard := 0
	while picked == _last_pattern_type and guard < 8:
		picked = pool[rng.randi_range(0, pool.size() - 1)]
		guard += 1
	return picked

func _safe_player_name() -> String:
	var n: String = Global.player_name.strip_edges()
	if n == "":
		return "Invitado"
	return n

func _setup_audio() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientPlayer"
	_ambient_player.bus = "Master"
	_ambient_player.volume_db = -16.0
	_ambient_player.stream = AMBIENT_STREAM
	_ambient_player.finished.connect(_on_ambient_finished)
	add_child(_ambient_player)
	_ambient_player.play()

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	_sfx_player.bus = "Master"
	_sfx_player.volume_db = -5.0
	add_child(_sfx_player)

func _on_ambient_finished() -> void:
	if _ambient_player and _ambient_player.stream and is_inside_tree():
		_ambient_player.play()

func _play_sfx(stream: AudioStream) -> void:
	if _sfx_player == null or stream == null:
		return
	_sfx_player.stream = stream
	_sfx_player.play()

func _update_hud() -> void:
	hud_score.text = "Puntaje: %d" % score
	hud_lives.text = "Vidas: %d" % lives

func _dir_rotation(dir: int) -> float:
	match dir:
		Dir.RIGHT: return 0.0
		Dir.UP: return -PI / 2.0
		Dir.LEFT: return PI
		Dir.DOWN: return PI / 2.0
		_: return 0.0

func _rotate_clockwise(dir: int) -> int:
	match dir:
		Dir.UP: return int(Dir.RIGHT)
		Dir.RIGHT: return int(Dir.DOWN)
		Dir.DOWN: return int(Dir.LEFT)
		Dir.LEFT: return int(Dir.UP)
		_: return int(Dir.RIGHT)

func _get_available_fishes() -> Array[Texture2D]:
	var fishes: Array[Texture2D] = FISH_TEXTURES.duplicate()
	if gold_unlocked:
		fishes.append(FISH_GOLD)
	if shark_unlocked:
		fishes.append(SHARK)
	return fishes

func _make_texture_item(texture: Texture2D, dir: int = Dir.RIGHT, kind: String = "fish") -> Dictionary:
	return {"kind": kind, "texture": texture, "text": "", "dir": dir}

func _make_text_item(text: String, dir: int = Dir.RIGHT, kind: String = "number") -> Dictionary:
	return {"kind": kind, "texture": null, "text": text, "dir": dir}

func _generate_puzzle() -> Dictionary:
	var pattern_type: int = _get_pattern_type()
	_current_pattern_type = pattern_type
	_last_pattern_type = pattern_type

	match pattern_type:
		PatternType.FISH_DIRECTION:
			return _generate_fish_direction_puzzle()
		PatternType.FISH_COLOR:
			return _generate_fish_color_puzzle()
		PatternType.FISH_BOTH:
			return _generate_fish_both_puzzle()
		PatternType.NUMBER_ADD:
			return _generate_number_add_puzzle()
		PatternType.NUMBER_ALTERNATE:
			return _generate_number_alternate_puzzle()
		PatternType.NUMBER_MULTIPLY:
			return _generate_number_multiply_puzzle()
		PatternType.SHAPE_PATTERN:
			return _generate_shape_puzzle()
		PatternType.TRASH_PATTERN:
			return _generate_trash_puzzle()
		_:
			return _generate_fish_direction_puzzle()

func _generate_fish_direction_puzzle() -> Dictionary:
	var seq: Array = []
	var fishes := _get_available_fishes()
	var fish: Texture2D = fishes[rng.randi_range(0, fishes.size() - 1)]
	var a := rng.randi_range(0, 3)
	var b := rng.randi_range(0, 3)
	while b == a:
		b = rng.randi_range(0, 3)

	for i in range(5):
		var dir: int = a if i % 2 == 0 else b
		seq.append(_make_texture_item(fish, dir, "fish"))

	return {"seq": seq, "answer": _make_texture_item(fish, b, "fish")}

func _generate_fish_color_puzzle() -> Dictionary:
	var seq: Array = []
	var fishes := _get_available_fishes()
	var f1: Texture2D = fishes[rng.randi_range(0, fishes.size() - 1)]
	var f2: Texture2D = fishes[rng.randi_range(0, fishes.size() - 1)]
	while f2 == f1:
		f2 = fishes[rng.randi_range(0, fishes.size() - 1)]

	var dir := rng.randi_range(0, 3)
	for i in range(5):
		var fish: Texture2D = f1 if i % 2 == 0 else f2
		seq.append(_make_texture_item(fish, dir, "fish"))

	return {"seq": seq, "answer": _make_texture_item(f2, dir, "fish")}

func _generate_fish_both_puzzle() -> Dictionary:
	var seq: Array = []
	var fishes := _get_available_fishes()
	var f1: Texture2D = fishes[rng.randi_range(0, fishes.size() - 1)]
	var f2: Texture2D = fishes[rng.randi_range(0, fishes.size() - 1)]
	while f2 == f1:
		f2 = fishes[rng.randi_range(0, fishes.size() - 1)]

	var d := rng.randi_range(0, 3)
	for i in range(5):
		var fish: Texture2D = f1 if i % 2 == 0 else f2
		seq.append(_make_texture_item(fish, d, "fish"))
		d = _rotate_clockwise(d)

	return {"seq": seq, "answer": _make_texture_item(f2, d, "fish")}

func _generate_number_add_puzzle() -> Dictionary:
	var seq: Array = []
	var start := rng.randi_range(1, 12)
	var step := rng.randi_range(2, 6)
	for i in range(5):
		seq.append(_make_text_item(str(start + (i * step)), Dir.RIGHT, "number"))
	return {"seq": seq, "answer": _make_text_item(str(start + (5 * step)), Dir.RIGHT, "number")}

func _generate_number_alternate_puzzle() -> Dictionary:
	var seq: Array = []
	var value := rng.randi_range(4, 15)
	var inc_a := rng.randi_range(1, 4)
	var inc_b := rng.randi_range(3, 7)
	while inc_b == inc_a:
		inc_b = rng.randi_range(3, 7)

	for i in range(5):
		seq.append(_make_text_item(str(value), Dir.RIGHT, "number"))
		value += inc_a if i % 2 == 0 else inc_b

	return {"seq": seq, "answer": _make_text_item(str(value), Dir.RIGHT, "number")}

func _generate_number_multiply_puzzle() -> Dictionary:
	var seq: Array = []
	var value := rng.randi_range(1, 5)
	var factor := rng.randi_range(2, 3)
	for i in range(5):
		seq.append(_make_text_item(str(value), Dir.RIGHT, "number"))
		value *= factor
	return {"seq": seq, "answer": _make_text_item(str(value), Dir.RIGHT, "number")}

func _generate_shape_puzzle() -> Dictionary:
	var seq: Array = []
	var a := SHAPE_LABELS[rng.randi_range(0, SHAPE_LABELS.size() - 1)]
	var b := SHAPE_LABELS[rng.randi_range(0, SHAPE_LABELS.size() - 1)]
	while b == a:
		b = SHAPE_LABELS[rng.randi_range(0, SHAPE_LABELS.size() - 1)]
	var c := SHAPE_LABELS[rng.randi_range(0, SHAPE_LABELS.size() - 1)]
	while c == a or c == b:
		c = SHAPE_LABELS[rng.randi_range(0, SHAPE_LABELS.size() - 1)]

	var pattern: Array[String] = [a, b, c]
	for i in range(5):
		seq.append(_make_text_item(pattern[i % pattern.size()], Dir.RIGHT, "shape"))

	return {"seq": seq, "answer": _make_text_item(pattern[5 % pattern.size()], Dir.RIGHT, "shape")}

func _generate_trash_puzzle() -> Dictionary:
	var seq: Array = []
	var t1: Texture2D = TRASH_TEXTURES[rng.randi_range(0, TRASH_TEXTURES.size() - 1)]
	var t2: Texture2D = TRASH_TEXTURES[rng.randi_range(0, TRASH_TEXTURES.size() - 1)]
	while t2 == t1:
		t2 = TRASH_TEXTURES[rng.randi_range(0, TRASH_TEXTURES.size() - 1)]

	var d := rng.randi_range(0, 3)
	for i in range(5):
		var tex: Texture2D = t1 if i % 2 == 0 else t2
		seq.append(_make_texture_item(tex, d, "trash"))
		d = _rotate_clockwise(d)

	return {"seq": seq, "answer": _make_texture_item(t2, d, "trash")}

func _render_sequence(seq: Array) -> void:
	for i in range(seq_icons.size()):
		_clear_item_visual(seq_icons[i], _seq_texts[i])

	for i in range(5):
		_render_item(seq[i] as Dictionary, seq_icons[i], _seq_texts[i])

	seq_qmark.visible = true

func _clear_item_visual(icon: TextureRect, label: Label) -> void:
	icon.texture = null
	icon.rotation = 0.0
	icon.scale = Vector2(1, 1)
	label.text = ""
	label.visible = false
	label.rotation = 0.0

func _render_item(item: Dictionary, icon: TextureRect, label: Label) -> void:
	_clear_item_visual(icon, label)
	var texture_v: Variant = item.get("texture", null)
	if texture_v != null and texture_v is Texture2D:
		icon.texture = texture_v as Texture2D
		icon.rotation = _dir_rotation(int(item.get("dir", Dir.RIGHT)))
	else:
		label.text = str(item.get("text", ""))
		label.visible = true
		label.rotation = 0.0

func _prepare_options(correct: Dictionary) -> void:
	var options: Array = [correct]
	var guard := 0
	while options.size() < 4 and guard < 80:
		var opt: Dictionary = _make_distractor(correct)
		if not _contains_item(options, opt):
			options.append(opt)
		guard += 1

	while options.size() < 4:
		options.append(_make_text_item(str(rng.randi_range(1, 99)), Dir.RIGHT, "number"))

	options.shuffle()
	_option_answers = options

	for i in range(4):
		option_buttons[i].disabled = false
		option_buttons[i].modulate = Color.WHITE
		option_icons[i].scale = Vector2(1, 1)
		_render_item(options[i] as Dictionary, option_icons[i], _option_texts[i])

func _make_distractor(correct: Dictionary) -> Dictionary:
	var kind: String = str(correct.get("kind", "fish"))
	match kind:
		"number":
			var n := int(correct.get("text", "0"))
			var delta := rng.randi_range(1, 6)
			if rng.randi_range(0, 1) == 0:
				delta *= -1
			return _make_text_item(str(maxi(n + delta, 0)), Dir.RIGHT, "number")
		"shape":
			return _make_text_item(SHAPE_LABELS[rng.randi_range(0, SHAPE_LABELS.size() - 1)], Dir.RIGHT, "shape")
		"trash":
			var tex: Texture2D = TRASH_TEXTURES[rng.randi_range(0, TRASH_TEXTURES.size() - 1)]
			return _make_texture_item(tex, rng.randi_range(0, 3), "trash")
		_:
			var fishes := _get_available_fishes()
			var fish: Texture2D = fishes[rng.randi_range(0, fishes.size() - 1)]
			return _make_texture_item(fish, rng.randi_range(0, 3), "fish")

func _contains_item(items: Array, candidate: Dictionary) -> bool:
	var candidate_key := _item_key(candidate)
	for item_v in items:
		if typeof(item_v) == TYPE_DICTIONARY and _item_key(item_v as Dictionary) == candidate_key:
			return true
	return false

func _items_equal(a: Dictionary, b: Dictionary) -> bool:
	return _item_key(a) == _item_key(b)

func _item_key(item: Dictionary) -> String:
	var texture_key := ""
	var texture_v: Variant = item.get("texture", null)
	if texture_v != null and texture_v is Texture2D:
		texture_key = (texture_v as Texture2D).resource_path
	return "%s|%s|%s|%d" % [str(item.get("kind", "")), texture_key, str(item.get("text", "")), int(item.get("dir", 0))]

func _new_round() -> void:
	round_index += 1
	feedback_label.text = ""

	var puzzle: Dictionary = _generate_puzzle()
	_correct_answer = puzzle["answer"] as Dictionary
	
	for b in option_buttons:
		b.modulate = Color.WHITE
		b.disabled = false
		
	_render_sequence(puzzle["seq"] as Array)
	_prepare_options(_correct_answer)

	_update_hud()
	selected_index = 0
	_update_selection()

func _disable_options(disabled: bool) -> void:
	for b in option_buttons:
		b.disabled = disabled

func _on_option_pressed(index: int) -> void:
	if index < 0 or index >= _option_answers.size():
		return

	_disable_options(true)

	var chosen: Dictionary = _option_answers[index] as Dictionary
	var correct := _items_equal(chosen, _correct_answer)

	if correct:
		_play_sfx(SFX_CORRECT)

		if _answer_uses_texture(_correct_answer, FISH_GOLD):
			score += 2
			feedback_label.text = "✨ ¡Correcto! Pez dorado salvado: +2 puntos"
		else:
			score += 1
			feedback_label.text = _correct_feedback_text()

		if score >= 10 and not gold_unlocked:
			gold_unlocked = true
			feedback_label.text = "✨ ¡Desbloqueaste el Pez Dorado! 🐡"
			_play_sfx(SFX_WIN)
			await get_tree().create_timer(1.5).timeout

		if score >= 15 and not shark_unlocked:
			shark_unlocked = true
			feedback_label.text = "⚡ ¡Cuidado! ¡Tiburón desbloqueado! 🦈"
			_play_sfx(SFX_WIN)
			await get_tree().create_timer(1.5).timeout

		option_buttons[index].modulate = Color(0.25, 1.0, 0.4)
	else:
		_play_sfx(SFX_WRONG)

		if _answer_uses_texture(_correct_answer, SHARK):
			lives -= 2
			feedback_label.text = "🦈 ¡El tiburón mordió! Has perdido 2 vidas"
		else:
			lives -= 1
			feedback_label.text = _wrong_feedback_text()

		lives = maxi(lives, 0)
		option_buttons[index].modulate = Color(1.0, 0.3, 0.3)

	_update_hud()

	await get_tree().create_timer(0.6).timeout

	if lives <= 0:
		_end_game()
		return

	_disable_options(false)
	_new_round()

func _answer_uses_texture(item: Dictionary, texture: Texture2D) -> bool:
	var texture_v: Variant = item.get("texture", null)
	return texture_v != null and texture_v is Texture2D and texture_v == texture

func _correct_feedback_text() -> String:
	match str(_correct_answer.get("kind", "fish")):
		"number": return "¡Correcto! Secuencia de números resuelta 🔢"
		"shape": return "¡Correcto! Patrón de figuras resuelto ⭐"
		"trash": return "¡Correcto! Limpiaste el océano ♻️"
		_: return "¡Correcto! 🐟"

func _wrong_feedback_text() -> String:
	match str(_correct_answer.get("kind", "fish")):
		"number": return "Ups... revisa la secuencia numérica"
		"shape": return "Ups... esa figura no seguía el patrón"
		"trash": return "Ups... era otro objeto del patrón"
		_: return "Ups... era otro pez"

func _update_selection() -> void:
	for i in range(option_buttons.size()):
		if i == selected_index:
			option_icons[i].scale = Vector2(1.1, 1.1)
			_option_texts[i].scale = Vector2(1.1, 1.1)
		else:
			option_icons[i].scale = Vector2(1, 1)
			_option_texts[i].scale = Vector2(1, 1)

func _move_horizontal(dir: int) -> void:
	var col := selected_index % 2
	var row := int(selected_index / 2)
	col = (col + dir + 2) % 2
	selected_index = row * 2 + col
	_update_selection()

func _move_vertical(dir: int) -> void:
	var col := selected_index % 2
	var row := int(selected_index / 2)
	row = (row + dir + 2) % 2
	selected_index = row * 2 + col
	_update_selection()

func _unhandled_input(event: InputEvent) -> void:
	if end_overlay.visible:
		if event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left"):
			end_selected = 1 - end_selected
			_update_end_selection()
		elif event.is_action_pressed("ui_accept"):
			if end_selected == 0:
				_restart()
			else:
				_go_menu()
		return
	
	if event.is_action_pressed("ui_right"):
		_move_horizontal(1)
	elif event.is_action_pressed("ui_left"):
		_move_horizontal(-1)
	elif event.is_action_pressed("ui_down"):
		_move_vertical(1)
	elif event.is_action_pressed("ui_up"):
		_move_vertical(-1)
	elif event.is_action_pressed("ui_accept"):
		if not option_buttons[selected_index].disabled:
			_on_option_pressed(selected_index)

func _end_game() -> void:
	Global.record_save_fish_result(score)
	_play_sfx(SFX_LOSE)

	end_overlay.visible = true
	end_title.text = "¡Fin del mini-juego!"
	end_score.text = "Puntaje final: %d" % score
	
	end_selected = 0
	_update_end_selection()
	btn_retry.grab_focus()

func _restart() -> void:
	lives = 3
	score = 0
	round_index = 0
	gold_unlocked = false
	shark_unlocked = false
	_last_pattern_type = -1
	end_overlay.visible = false
	_update_hud()
	_new_round()

func _update_end_selection() -> void:
	btn_retry.scale = Vector2(1, 1)
	btn_menu.scale = Vector2(1, 1)
	
	if end_selected == 0:
		btn_retry.scale = Vector2(1.1, 1.1)
	else:
		btn_menu.scale = Vector2(1.1, 1.1)

func _go_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_texture_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
