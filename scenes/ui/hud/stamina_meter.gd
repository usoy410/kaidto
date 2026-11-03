extends Control

## Noninteractive player stamina feedback; fully rested characters need no HUD clutter.
var _player: Player
@onready var bar: ProgressBar = $Bar
@onready var caption: Label = $Caption


func _ready() -> void:
	modulate.a = 0.0
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_instance_valid(_player): _player = NodeUtils.find_player(self)
	if _player == null: return
	var stamina: StaminaController = _player.movement_ctrl.stamina
	bar.max_value = stamina.max_stamina
	bar.value = stamina.current
	caption.text = "Pagod" if stamina.exhausted else "Lakas"
	bar.modulate = Color("ba6045") if stamina.exhausted else Color("86954b")
	$Percent.text = "%d%%" % roundi(100.0 * stamina.current / maxf(stamina.max_stamina,1.0))
	var target := 1.0 if stamina.current < stamina.max_stamina - 0.001 else 0.0
	modulate.a = move_toward(modulate.a, target, delta * 3.0)
	visible = modulate.a > 0.0
