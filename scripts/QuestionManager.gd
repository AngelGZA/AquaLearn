extends Node
class_name QuestionManager

const DEFAULT_QUESTIONS_PATH: String = "res://data/questions.json"

var db: Dictionary = {}
var used_ids: Dictionary = {}
var last_question_id_by_subject: Dictionary = {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

# Carga un banco de preguntas desde res://, user:// o una ruta del sistema.
# Devuelve true si se cargó al menos una pregunta válida.
func load_questions(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("No se pudo abrir el banco de preguntas: " + path)
		return false

	var text := file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(text)
	var normalized: Dictionary = QuestionManager.normalize_questions(parsed)
	if normalized.is_empty():
		push_error("JSON de preguntas inválido o sin preguntas utilizables: " + path)
		return false

	db.clear()
	used_ids.clear()
	last_question_id_by_subject.clear()

	for subj_v in normalized.get("subjects", []):
		if typeof(subj_v) != TYPE_DICTIONARY:
			continue
		var subj: Dictionary = subj_v as Dictionary
		var sid: String = str(subj.get("id", "")).strip_edges()
		var questions: Array = subj.get("questions", [])
		if sid == "" or questions.is_empty():
			continue

		db[sid] = {
			"name": str(subj.get("name", sid)),
			"color": str(subj.get("color", "")),
			"questions": questions
		}
		used_ids[sid] = {}
		last_question_id_by_subject[sid] = ""

	return has_questions()

func has_questions() -> bool:
	for sid in db.keys():
		var questions: Array = db[sid].get("questions", [])
		if not questions.is_empty():
			return true
	return false

func get_total_questions() -> int:
	var total := 0
	for sid in db.keys():
		var questions: Array = db[sid].get("questions", [])
		total += questions.size()
	return total

func get_random_subject_id() -> String:
	var keys: Array = []
	for sid in db.keys():
		var questions: Array = db[sid].get("questions", [])
		if not questions.is_empty():
			keys.append(sid)
	if keys.is_empty():
		return ""
	return str(keys[rng.randi_range(0, keys.size() - 1)])

func get_question(subject_id: String, min_diff: int, max_diff: int) -> Dictionary:
	if subject_id == "" or not db.has(subject_id):
		subject_id = get_random_subject_id()
	if subject_id == "" or not db.has(subject_id):
		return {}

	var all_q: Array = db[subject_id]["questions"]
	var candidates: Array = _filter_questions(subject_id, all_q, min_diff, max_diff, true)

	if candidates.is_empty():
		# Cuando ya se usaron todas las preguntas de ese rango, reiniciamos solo ese rango.
		_clear_used_in_range(subject_id, all_q, min_diff, max_diff)
		candidates = _filter_questions(subject_id, all_q, min_diff, max_diff, true)

	if candidates.is_empty():
		# Si el archivo cargado no tiene preguntas en esa dificultad, usamos cualquier dificultad de la materia.
		candidates = _filter_questions(subject_id, all_q, 1, 4, false)

	if candidates.is_empty():
		return {}

	var pick: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)] as Dictionary
	var qid: String = str(pick.get("id", ""))
	used_ids[subject_id][qid] = true
	last_question_id_by_subject[subject_id] = qid
	return pick

func _filter_questions(subject_id: String, all_q: Array, min_diff: int, max_diff: int, avoid_used: bool) -> Array:
	var candidates: Array = []
	var last_id: String = str(last_question_id_by_subject.get(subject_id, ""))

	for q_v in all_q:
		if typeof(q_v) != TYPE_DICTIONARY:
			continue
		var q: Dictionary = q_v as Dictionary
		var d: int = int(q.get("difficulty", 1))
		if d < min_diff or d > max_diff:
			continue

		var qid: String = str(q.get("id", ""))
		if avoid_used and used_ids.has(subject_id) and used_ids[subject_id].has(qid):
			continue
		# Evita repetir exactamente la misma pregunta de forma inmediata cuando hay alternativas.
		if qid == last_id and all_q.size() > 1:
			continue
		candidates.append(q)

	# Si solo quedaba la última pregunta y no había alternativa, se permite.
	if candidates.is_empty() and last_id != "":
		for q_v in all_q:
			if typeof(q_v) != TYPE_DICTIONARY:
				continue
			var q: Dictionary = q_v as Dictionary
			var d: int = int(q.get("difficulty", 1))
			if d >= min_diff and d <= max_diff:
				var qid: String = str(q.get("id", ""))
				if not avoid_used or not used_ids[subject_id].has(qid):
					candidates.append(q)
	return candidates

func _clear_used_in_range(subject_id: String, all_q: Array, min_diff: int, max_diff: int) -> void:
	if not used_ids.has(subject_id):
		used_ids[subject_id] = {}
		return

	for q_v in all_q:
		if typeof(q_v) != TYPE_DICTIONARY:
			continue
		var q: Dictionary = q_v as Dictionary
		var d: int = int(q.get("difficulty", 1))
		if d >= min_diff and d <= max_diff:
			used_ids[subject_id].erase(str(q.get("id", "")))

func get_subject_name(subject_id: String) -> String:
	if not db.has(subject_id):
		return subject_id
	return str(db[subject_id].get("name", subject_id))

# Acepta varios formatos de JSON para que el botón de carga sea más amable:
# 1) Formato completo: {"subjects": [{"id", "name", "questions": [...]}]}
# 2) Formato simple: {"questions": [...]}
# 3) Lista directa: [{"prompt"/"question", "choices"/"options", "answer_index"/"answer"}]
static func normalize_questions(parsed: Variant) -> Dictionary:
	var normalized: Dictionary = {"version": "2.0", "subjects": []}
	var subjects_out: Array = []

	if typeof(parsed) == TYPE_DICTIONARY:
		var root: Dictionary = parsed as Dictionary
		if root.has("subjects") and typeof(root.get("subjects")) == TYPE_ARRAY:
			for subj_v in root.get("subjects", []):
				var subj: Dictionary = _normalize_subject(subj_v, subjects_out.size())
				if not subj.is_empty():
					subjects_out.append(subj)
		elif root.has("questions") and typeof(root.get("questions")) == TYPE_ARRAY:
			var subj_simple: Dictionary = _build_subject_from_questions("CUSTOM", "Preguntas cargadas", root.get("questions", []))
			if not subj_simple.is_empty():
				subjects_out.append(subj_simple)
	elif typeof(parsed) == TYPE_ARRAY:
		var subj_list: Dictionary = _build_subject_from_questions("CUSTOM", "Preguntas cargadas", parsed as Array)
		if not subj_list.is_empty():
			subjects_out.append(subj_list)

	if subjects_out.is_empty():
		return {}

	normalized["subjects"] = subjects_out
	return normalized

static func _normalize_subject(subj_v: Variant, subject_index: int) -> Dictionary:
	if typeof(subj_v) != TYPE_DICTIONARY:
		return {}
	var subj: Dictionary = subj_v as Dictionary
	var raw_name: String = str(subj.get("name", subj.get("subject", subj.get("materia", "Materia %d" % (subject_index + 1))))).strip_edges()
	if raw_name == "":
		raw_name = "Materia %d" % (subject_index + 1)

	var sid: String = str(subj.get("id", "")).strip_edges()
	if sid == "":
		sid = _make_subject_id(raw_name, subject_index)

	var questions_v: Variant = subj.get("questions", subj.get("preguntas", []))
	if typeof(questions_v) != TYPE_ARRAY:
		return {}

	var questions: Array = []
	var index := 0
	for q_v in questions_v:
		var q: Dictionary = _normalize_question(q_v, sid, index)
		if not q.is_empty():
			questions.append(q)
			index += 1

	if questions.is_empty():
		return {}

	return {
		"id": sid,
		"name": raw_name,
		"color": str(subj.get("color", "")),
		"questions": questions
	}

static func _build_subject_from_questions(sid: String, name: String, raw_questions: Array) -> Dictionary:
	var questions: Array = []
	var index := 0
	for q_v in raw_questions:
		var q: Dictionary = _normalize_question(q_v, sid, index)
		if not q.is_empty():
			questions.append(q)
			index += 1

	if questions.is_empty():
		return {}
	return {"id": sid, "name": name, "color": "", "questions": questions}

static func _normalize_question(q_v: Variant, subject_id: String, index: int) -> Dictionary:
	if typeof(q_v) != TYPE_DICTIONARY:
		return {}
	var q: Dictionary = q_v as Dictionary

	var prompt: String = str(q.get("prompt", q.get("question", q.get("pregunta", q.get("text", ""))))).strip_edges()
	if prompt == "":
		return {}

	var choices_v: Variant = q.get("choices", q.get("options", q.get("opciones", [])))
	if typeof(choices_v) != TYPE_ARRAY:
		return {}
	var choices: Array = []
	for choice in choices_v:
		choices.append(str(choice))
	if choices.size() < 2:
		return {}
	while choices.size() < 4:
		choices.append("-")
	if choices.size() > 4:
		choices = choices.slice(0, 4)

	var answer_index := -1
	if q.has("answer_index"):
		answer_index = int(q.get("answer_index"))
	elif q.has("correct_index"):
		answer_index = int(q.get("correct_index"))
	elif q.has("respuesta_index"):
		answer_index = int(q.get("respuesta_index"))
	else:
		var answer_v: Variant = q.get("answer", q.get("correct", q.get("respuesta", null)))
		if typeof(answer_v) == TYPE_INT or typeof(answer_v) == TYPE_FLOAT:
			answer_index = int(answer_v)
		else:
			var answer_text: String = str(answer_v).strip_edges().to_lower()
			for i in range(choices.size()):
				if str(choices[i]).strip_edges().to_lower() == answer_text:
					answer_index = i
					break

	if answer_index < 0 or answer_index >= choices.size():
		return {}

	var difficulty: int = clampi(int(q.get("difficulty", q.get("dificultad", 1))), 1, 4)
	var qid: String = str(q.get("id", "")).strip_edges()
	if qid == "":
		qid = "%s-%03d" % [subject_id, index + 1]

	return {
		"id": qid,
		"difficulty": difficulty,
		"prompt": prompt,
		"choices": choices,
		"answer_index": answer_index,
		"explanation": str(q.get("explanation", q.get("explicacion", "")))
	}

static func _make_subject_id(name: String, index: int) -> String:
	var clean := ""
	var upper_name := name.to_upper()
	for i in range(upper_name.length()):
		var ch := upper_name.substr(i, 1)
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			clean += ch
		elif ch == " " or ch == "_" or ch == "-":
			clean += "_"
	clean = clean.strip_edges()
	if clean == "":
		clean = "SUBJECT_%d" % (index + 1)
	return clean
