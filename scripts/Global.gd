extends Node

var player_name := ""
var score := 0
var contaminacion_final := 0.0
var desempeno_final := 0

# Estadísticas para la pantalla de resultados
var subject_stats: Dictionary = {} # {"MATH": {"total": 4, "correct": 3}, ...}
var total_questions := 0
var correct_answers := 0
var trash_collected := 0
var session_time_left := 0.0
var last_main_outcome := ""

# Ruta al banco de preguntas.
# Por defecto usa el archivo incluido en el proyecto.
# Si el usuario carga un JSON desde el menú, se guarda en user://questions.json
# y se actualiza esta variable.
var questions_path: String = "res://data/questions.json"

# -----------------------------
# Base de datos local (JSON)
# -----------------------------

const PLAYERS_DB_PATH: String = "user://players_db.json"


func _make_empty_db() -> Dictionary:
	return {"players": {}}


func load_players_db() -> Dictionary:
	# Lee un JSON simple desde user:// para guardar estadísticas.
	if not FileAccess.file_exists(PLAYERS_DB_PATH):
		return _make_empty_db()

	var text: String = FileAccess.get_file_as_string(PLAYERS_DB_PATH)
	if text.strip_edges() == "":
		return _make_empty_db()

	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _make_empty_db()

	var db: Dictionary = parsed as Dictionary
	if not db.has("players"):
		db["players"] = {}
	return db


func save_players_db(db: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(PLAYERS_DB_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(db, "\t"))
	f.close()


func _ensure_player_record(players: Dictionary, name: String) -> Dictionary:
	if players.has(name) and typeof(players[name]) == TYPE_DICTIONARY:
		return players[name] as Dictionary

	var rec: Dictionary = {
		"name": name,
		"main": {
			"games": 0,
			"best_score": 0,
			"total_score": 0,
			"best_accuracy": 0.0,
			"total_questions": 0,
			"correct_answers": 0,
			"best_trash": 0
		},
		"save_fish": {
			"games": 0,
			"best_score": 0,
			"total_score": 0
		},
		"last_played": ""
	}
	players[name] = rec
	return rec


func record_main_game_result() -> void:
	# Guarda la partida actual en la DB (acumulado por jugador).
	var pname: String = player_name.strip_edges()
	if pname == "":
		pname = "Invitado"

	var db: Dictionary = load_players_db()
	var players_v: Variant = db.get("players", {})
	var players: Dictionary = {}
	if typeof(players_v) == TYPE_DICTIONARY:
		players = players_v as Dictionary

	var rec: Dictionary = _ensure_player_record(players, pname)
	var main_v: Variant = rec.get("main", {})
	var main: Dictionary = {}
	if typeof(main_v) == TYPE_DICTIONARY:
		main = main_v as Dictionary

	main["games"] = int(main.get("games", 0)) + 1
	main["total_score"] = int(main.get("total_score", 0)) + int(score)
	main["best_score"] = maxi(int(main.get("best_score", 0)), int(score))
	main["best_trash"] = maxi(int(main.get("best_trash", 0)), int(trash_collected))

	main["total_questions"] = int(main.get("total_questions", 0)) + int(total_questions)
	main["correct_answers"] = int(main.get("correct_answers", 0)) + int(correct_answers)

	var acc: float = 0.0
	if int(total_questions) > 0:
		acc = float(correct_answers) / float(total_questions)
	var best_acc: float = float(main.get("best_accuracy", 0.0))
	best_acc = maxf(best_acc, acc * 100.0)
	main["best_accuracy"] = best_acc

	rec["main"] = main
	rec["last_played"] = Time.get_datetime_string_from_system()
	players[pname] = rec

	db["players"] = players
	save_players_db(db)


func record_save_fish_result(minigame_score: int) -> void:
	var pname: String = player_name.strip_edges()
	if pname == "":
		pname = "Invitado"

	var db: Dictionary = load_players_db()
	var players_v: Variant = db.get("players", {})
	var players: Dictionary = {}
	if typeof(players_v) == TYPE_DICTIONARY:
		players = players_v as Dictionary

	var rec: Dictionary = _ensure_player_record(players, pname)
	var sf_v: Variant = rec.get("save_fish", {})
	var sf: Dictionary = {}
	if typeof(sf_v) == TYPE_DICTIONARY:
		sf = sf_v as Dictionary

	sf["games"] = int(sf.get("games", 0)) + 1
	sf["total_score"] = int(sf.get("total_score", 0)) + int(minigame_score)
	sf["best_score"] = maxi(int(sf.get("best_score", 0)), int(minigame_score))

	rec["save_fish"] = sf
	rec["last_played"] = Time.get_datetime_string_from_system()
	players[pname] = rec

	db["players"] = players
	save_players_db(db)


func get_players_sorted_by_best_score(limit: int = 20) -> Array[Dictionary]:
	var db: Dictionary = load_players_db()
	var players_v: Variant = db.get("players", {})
	if typeof(players_v) != TYPE_DICTIONARY:
		return []
	var players: Dictionary = players_v as Dictionary

	var out: Array[Dictionary] = []
	for k in players.keys():
		var rec_v: Variant = players[k]
		if typeof(rec_v) != TYPE_DICTIONARY:
			continue
		out.append(rec_v as Dictionary)

	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var am: Dictionary = a.get("main", {})
		var bm: Dictionary = b.get("main", {})
		var ascore: int = int(am.get("best_score", 0))
		var bscore: int = int(bm.get("best_score", 0))
		return ascore > bscore
	)

	if limit > 0 and out.size() > limit:
		var trimmed: Array[Dictionary] = []
		for i: int in range(limit):
			trimmed.append(out[i])
		out = trimmed
	return out
