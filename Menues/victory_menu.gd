extends Control
## Shown when the player finishes the level (GameManager.level_won). The game stays paused until
## the player goes on to the next level, restarts this one or goes back to the main menu.

var has_won: bool = false:
	set(value):
		has_won = value
		visible = has_won
		get_tree().paused = has_won
		# Toggle mouse visibility for UI interaction
		if has_won:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # Adjust if your game uses a different mode


func _ready() -> void:
	visible = false
	GameManager.level_won.connect(_on_level_won)
	$VBoxContainer/NextButton.pressed.connect(_on_next_pressed)
	$VBoxContainer/RestartButton.pressed.connect(_on_restart_pressed)
	$VBoxContainer/MenuButton.pressed.connect(_on_main_menu_pressed)


func _unhandled_input(event: InputEvent) -> void:
	# The pause menu must not open on top of the victory screen
	if has_won and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()


func _on_level_won() -> void:
	# No next level after the last one and on generated maps
	$VBoxContainer/NextButton.visible = GameManager.next_level_path() != ""
	has_won = true


# Loads the next level of GameManager.LEVELS into the game scene (same as picking it in Level Select)
func _on_next_pressed() -> void:
	var next := GameManager.next_level_path()
	if next == "":
		return
	has_won = false
	GameManager.current_level_path = next
	GameManager.reset_game()


func _on_restart_pressed() -> void:
	has_won = false
	GameManager.reset_game()


func _on_main_menu_pressed() -> void:
	# Always unpause before changing scenes, otherwise the new scene will start frozen!
	get_tree().paused = false
	SceneFader.change_scene("res://Menues/main_menu.tscn")
