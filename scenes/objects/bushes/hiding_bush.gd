class_name HidingBush
extends Area2D

## Bush concealment updates as occupants move across the active base's exclusion radius.
signal player_hidden(is_hidden: bool)
@export_range(0.1, 1.0) var concealed_opacity: float = 0.65
@export var fade_duration: float = 0.2
@onready var sprite: Sprite2D = $Sprite2D
@onready var light_occluder: LightOccluder2D = $LightOccluder2D
var _fade_tween: Tween
var _fade_target := 1.0
var _occupants: Array = []


func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	add_to_group("bushes")
	add_to_group("props")
	if not body_entered.is_connected(_on_body_entered): body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited): body_exited.connect(_on_body_exited)


func _physics_process(_delta: float) -> void:
	_occupants = _occupants.filter(is_instance_valid)
	var concealed := false
	for body in _occupants:
		if not "is_hidden" in body: continue
		var eligible := StealthRules.can_hide(body)
		_set_hidden(body, eligible)
		concealed = concealed or eligible
	_animate_opacity(concealed_opacity if concealed else 1.0)


func _on_body_entered(body: Node2D) -> void:
	if not _occupants.has(body): _occupants.append(body)
	_physics_process(0.0)


func _on_body_exited(body: Node2D) -> void:
	_occupants.erase(body)
	var still_hidden := false
	if body.is_inside_tree() and StealthRules.can_hide(body):
		for bush in get_tree().get_nodes_in_group("bushes"):
			if bush != self and bush.overlaps_body(body): still_hidden = true
	_set_hidden(body, still_hidden)
	_physics_process(0.0)


func _set_hidden(body: Node2D, hidden: bool) -> void:
	if not "is_hidden" in body or body.is_hidden == hidden: return
	if body.has_method("set_concealed"): body.set_concealed(hidden)
	else:
		body.is_hidden = hidden
		player_hidden.emit(hidden)


## Avoid starting a new tween every physics tick when eligibility is unchanged.
func _animate_opacity(target_alpha: float) -> void:
	if sprite == null or is_equal_approx(target_alpha, _fade_target): return
	_fade_target = target_alpha
	if _fade_tween and _fade_tween.is_valid(): _fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(sprite, "modulate:a", target_alpha, fade_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
