extends Control

@onready var dash_list: VBoxContainer = $DashboardPanel/DashMargin/DashVBox/DashScroll/DashList
@onready var dash_row_template: Panel = $DashboardPanel/DashMargin/DashVBox/DashScroll/DashList/DashRowTemplate
@onready var back_btn: TextureButton = $BackBtn

func _ready() -> void:
	back_btn.focus_mode = Control.FOCUS_ALL
	back_btn.grab_focus()
	_refresh_dashboard()


func _refresh_dashboard() -> void:
	for c in dash_list.get_children():
		if c == dash_row_template:
			continue
		c.queue_free()

	var players: Array[Dictionary] = Global.get_players_sorted_by_best_score(20)

	if players.is_empty():
		var empty_card: Panel = dash_row_template.duplicate() as Panel
		empty_card.visible = true
		(empty_card.get_node("CardMargin/CardVBox/Top/Rank") as Label).text = "#-"
		(empty_card.get_node("CardMargin/CardVBox/Top/Name") as Label).text = "Aún no hay récords guardados"
		(empty_card.get_node("CardMargin/CardVBox/Top/BestBadge") as Label).text = "Sin datos"
		(empty_card.get_node("CardMargin/CardVBox/Stats/StatPoints/Best") as Label).text = "-"
		(empty_card.get_node("CardMargin/CardVBox/Stats/StatGames/Games") as Label).text = "-"
		(empty_card.get_node("CardMargin/CardVBox/Stats/StatAccuracy/Accuracy") as Label).text = "-"
		(empty_card.get_node("CardMargin/CardVBox/Stats/StatLastPlayed/LastPlayed") as Label).text = "Juega una partida para ver información aquí"
		dash_list.add_child(empty_card)
		return

	var rank := 1
	for rec in players:
		var main_v: Variant = rec.get("main", {})
		var main: Dictionary = {}
		if typeof(main_v) == TYPE_DICTIONARY:
			main = main_v as Dictionary

		var row: Panel = dash_row_template.duplicate() as Panel
		row.visible = true

		var best_score: int = int(main.get("best_score", 0))
		var games: int = int(main.get("games", 0))
		var accuracy: float = float(main.get("best_accuracy", 0.0))
		var last_played: String = _format_last_played(str(rec.get("last_played", "")))

		(row.get_node("CardMargin/CardVBox/Top/Rank") as Label).text = "#%d" % rank
		(row.get_node("CardMargin/CardVBox/Top/Name") as Label).text = str(rec.get("name", ""))
		(row.get_node("CardMargin/CardVBox/Top/BestBadge") as Label).text = "%d pts" % best_score
		(row.get_node("CardMargin/CardVBox/Stats/StatPoints/Best") as Label).text = str(best_score)
		(row.get_node("CardMargin/CardVBox/Stats/StatGames/Games") as Label).text = str(games)
		(row.get_node("CardMargin/CardVBox/Stats/StatAccuracy/Accuracy") as Label).text = "%.0f%%" % accuracy
		(row.get_node("CardMargin/CardVBox/Stats/StatLastPlayed/LastPlayed") as Label).text = last_played

		dash_list.add_child(row)
		rank += 1


func _format_last_played(value: String) -> String:
	if value.strip_edges() == "":
		return "-"

	var clean := value.replace("T", " ")
	var parts := clean.split(" ", false)
	if parts.size() >= 2:
		var date_parts := str(parts[0]).split("-", false)
		var time_parts := str(parts[1]).split(":", false)
		if date_parts.size() == 3 and time_parts.size() >= 2:
			return "%s/%s/%s  %s:%s" % [date_parts[2], date_parts[1], date_parts[0], time_parts[0], time_parts[1]]

	return clean


func _on_back_btn_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
