extends Button

## Toggle feedback reflects actual crouch state, including keyboard changes.
var _player: Player


func _ready() -> void:
	pressed.connect(_toggle)


func _toggle() -> void:
	if not is_instance_valid(_player): _player = NodeUtils.find_player(self)
	if _player != null: _player.get_node("PlayerStealth").toggle()


func _process(_delta: float) -> void:
	if not is_instance_valid(_player): _player = NodeUtils.find_player(self)
	if _player != null:
		button_pressed = _player.movement_ctrl.is_crouching
		text = "Nakayuko [Ctrl]" if button_pressed else "Yuko [Ctrl]"
