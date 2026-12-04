extends Area3D

## true: the player has to use the Bomb here to win (level_1).
## false: just reaching this spot wins, e.g. behind the city gate of a generated level.
@export var needs_bomb := true
## Optional: played when the bomb is used here (e.g. the landslide of the final tile). It wins the
## level itself when it is done. Without it the level is won right away.
@export var finale: Node
## Shown in the objectives (top left) once the player needs to use the bomb
@export var objective := "Use the Bomb at the target"

var bomb_used := false
var _player: Node3D   # the player while standing in the zone

func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		if not needs_bomb:
			GameManager.show_message.emit("You escaped through the gate!")
			GameManager.win_level()
			return
		_player = body
		body.add_nearby_target(self)  # the hint is shown above the object (Menues/interaction_prompt.gd)
		_auto_plant()

func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player = null
		body.remove_nearby_target(self)

# Also when the player picks the bomb up right here
func _physics_process(_delta: float) -> void:
	if _player and needs_bomb and not bomb_used:
		_auto_plant()

# The bomb is used by itself as soon as the player reaches the target with it, in whatever slot it is
func _auto_plant() -> void:
	if not needs_bomb or bomb_used or not GameManager.consume_item(Collectible.ItemType.BOMB):
		return
	_use_bomb()

# Called by the player when they use an item here (E). Returns true if the item was used up.
func try_use_item(item_type: Collectible.ItemType) -> bool:
	if not needs_bomb or bomb_used or item_type != Collectible.ItemType.BOMB:
		return false
	_use_bomb()
	return true

func _use_bomb() -> void:
	bomb_used = true
	if finale and finale.has_method("play"):
		finale.call("play")
		return
	# Player used the bomb at the end -> WIN!
	GameManager.show_message.emit("You won! You successfully used the bomb to finish the game!")
	GameManager.win_level()


# Shown above the target spot (Menues/interaction_prompt.gd)
func get_prompt(_player: Node) -> String:
	if not needs_bomb or bomb_used or GameManager.has_item(Collectible.ItemType.BOMB):
		return ""   # (with the bomb it is planted by itself)
	return "Needs the Bomb"
