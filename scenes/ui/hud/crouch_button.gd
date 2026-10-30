extends ActionButton

## Toggle feedback reflects actual crouch state, including keyboard changes.
var _player: Player


func _ready() -> void:
	super._ready()
	pressed.connect(_toggle)


func _toggle() -> void:
	if not is_instance_valid(_player): _player = NodeUtils.find_player(self)
	if _player != null: _player.get_node("PlayerStealth").toggle()


func _process(_delta: float) -> void:
	if not is_instance_valid(_player): _player = NodeUtils.find_player(self)
	if _player != null:
		var crouched := _player.movement_ctrl.is_crouching
		set_pressed_no_signal(crouched)
		if is_active != crouched:
			is_active = crouched
			bounce()
		tooltip_text = "Tumayo (Ctrl)" if crouched else "Yuko (Ctrl)"
