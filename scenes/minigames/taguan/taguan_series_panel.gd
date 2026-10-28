class_name TaguanSeriesPanel
extends CenterContainer

## Reuses the game's handwritten theme for match setup and round summaries.
signal start_requested(rounds: int)
signal next_requested
signal replay_requested
signal leave_requested
var title: Label
var detail: Label
var rounds: OptionButton
var primary: Button
var leave: Button
var mode := "setup"

func _ready() -> void:
	_build_controls()

## Headless scene callers may request a screen before the first ready notification.
func _build_controls() -> void:
	if title != null: return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(430, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("39291f")
	style.border_color = Color("c49b60")
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.content_margin_left = 24; style.content_margin_right = 24
	style.content_margin_top = 20; style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	title = Label.new(); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	detail = Label.new(); detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 20)
	column.add_child(detail)
	rounds = OptionButton.new()
	rounds.add_item("3 rounds", 3); rounds.add_item("5 rounds", 5)
	rounds.custom_minimum_size.y = 44
	column.add_child(rounds)
	primary = Button.new(); primary.custom_minimum_size.y = 44
	primary.pressed.connect(_on_primary)
	column.add_child(primary)
	leave = Button.new(); leave.text = "Bumalik sa barrio"; leave.custom_minimum_size.y = 44
	leave.pressed.connect(func(): leave_requested.emit())
	column.add_child(leave)
	hide()

func show_setup() -> void:
	_build_controls()
	mode = "setup"
	title.text = "TAGUAN"
	detail.text = "Ilang rounds ang lalaruin?\nMaiba Taya muna para sa unang taya."
	rounds.visible = true
	primary.text = "Simulan ang Maiba Taya"
	show()
	if primary.is_inside_tree(): primary.grab_focus()

func show_results(series: TaguanSeries) -> void:
	_build_controls()
	mode = "final" if series.is_complete() else "round"
	rounds.visible = false
	title.text = "TAPOS ANG LARO!" if mode == "final" else "ROUND %d / %d" % [series.round_number, series.round_limit]
	var lines: Array[String] = []
	for result in series.results:
		lines.append("%d. Taya: %s | Ligtas: %d | Huli: %d" % [result.round, result.seeker, result.saved, result.caught])
	if mode == "final":
		var total_saved := 0
		var total_caught := 0
		for result in series.results:
			total_saved += result.saved
			total_caught += result.caught
		lines.append("\nKabuuan — Ligtas: %d | Huli: %d" % [total_saved, total_caught])
	if mode == "round":
		lines.append("\nSusunod na taya: " + MaibaTayaLogic._get_name(series.next_seeker))
		lines.append("Unang nahuli ang taya." if series.first_caught != null else "Walang nahuli — parehong taya.")
	detail.text = "\n".join(lines)
	primary.text = "Laro ulit" if mode == "final" else "Susunod na round"
	show()
	if primary.is_inside_tree(): primary.grab_focus()

func _on_primary() -> void:
	match mode:
		"setup": start_requested.emit(rounds.get_selected_id())
		"round": next_requested.emit()
		"final": replay_requested.emit()
