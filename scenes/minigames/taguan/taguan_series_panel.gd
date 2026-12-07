class_name TaguanSeriesPanel
extends CenterContainer

## Reuses the game's handwritten theme for match setup and round summaries.
signal start_requested(rounds: int)
signal next_requested
signal replay_requested
signal leave_requested
var title: Label
var detail: Label
var round_choice: OptionButton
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
	round_choice = OptionButton.new()
	round_choice.add_item("3 rounds [3]", 3)
	round_choice.add_item("5 rounds [5]", 5)
	round_choice.custom_minimum_size.y = 42
	round_choice.add_theme_font_override("font", MenuStyle.FONT)
	round_choice.add_theme_font_size_override("font_size", 20)
	column.add_child(round_choice)
	primary = MenuStyle.action_button(column, "", _on_primary, true)
	leave = MenuStyle.action_button(column, "", func(): leave_requested.emit())
	hide()

func show_setup() -> void:
	_build_controls()
	mode = "setup"
	title.text = "TAGUAN"
	detail.text = "Ilang rounds ang lalaruin?\nMaiba Taya muna para sa unang taya."
	round_choice.show()
	primary.text = "Simulan ang Maiba Taya [Enter]"
	leave.text = "Bumalik sa barrio [Esc]"
	show()

func show_results(series: TaguanSeries) -> void:
	_build_controls()
	mode = "final" if series.is_complete() else "round"
	round_choice.hide()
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
	primary.text = "Laro ulit [Enter]" if mode == "final" else "Susunod na round [Enter]"
	leave.text = "Tapusin ang laro [Esc]"
	show()

func _on_primary() -> void:
	match mode:
		"setup": start_requested.emit(round_choice.get_selected_id())
		"round": next_requested.emit()
		"final": replay_requested.emit()

func _input(event: InputEvent) -> void:
	if not (visible and event is InputEventKey and event.pressed and not event.echo): return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match key:
		KEY_3, KEY_5:
			if mode != "setup": return
			round_choice.select(0 if key == KEY_3 else 1)
		KEY_ENTER, KEY_KP_ENTER: _on_primary()
		KEY_ESCAPE: leave_requested.emit()
		_: return
	get_viewport().set_input_as_handled()
	get_window().set_input_as_handled()
